#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
tiebakit.py — 百度贴吧协议原型（只读、匿名）

验证目标：
  1. 旧版 form 通道：/c/f/frs/page  + MD5 sign          -> JSON 吧页列表
  2. 新版 pb  通道：/c/f/pb/page?cmd=302001&format=protobuf -> 帖子正文
  3. tbs 探测：/dc/common/tbs

三条协议事实（来自实测 + 公开实现）：
  * sign = MD5("按 key 排序后的 k=v 直接拼接" + "tiebaclient!!!")，大写十六进制
  * pb 通道是 multipart/form-data，只有一个 part：name="data" filename="file"，
    内容是一段 protobuf（PbPageRequest），边界固定可用 "--------7da3d81520810*"
  * 匿名也能读，登录态只是往 CommonRequest 里塞 BDUSS / stoken，并在 multipart
    里多一个 stoken 字段；本原型不带账号。

用法：
  python tiebakit.py tbs
  python tiebakit.py forum iphone [page]
  python tiebakit.py thread 11244842932 [page]
  python tiebakit.py dump 11244842932 [page]     # 打印解析后的 protobuf 树
"""

import gzip
import hashlib
import json
import re
import struct
import sys
import time
import urllib.parse
import urllib.request
import uuid

UA_FORM = "bdtb for Android 7.2.0.0"
UA_PB = "tieba/12.52.1.0"
SECRET = "tiebaclient!!!"
BOUNDARY = "--------7da3d81520810*"

# ---------------------------------------------------------------- 基础工具

def varint(n: int) -> bytes:
    n &= (1 << 64) - 1
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def read_varint(buf: bytes, i: int):
    shift = 0
    val = 0
    while True:
        b = buf[i]
        i += 1
        val |= (b & 0x7F) << shift
        if not b & 0x80:
            return val, i
        shift += 7


def f_varint(field: int, value: int) -> bytes:
    return varint(field << 3) + varint(value)


def f_str(field: int, value: str) -> bytes:
    if not value:
        return b""
    raw = value.encode("utf-8")
    return varint((field << 3) | 2) + varint(len(raw)) + raw


def f_msg(field: int, body: bytes) -> bytes:
    return varint((field << 3) | 2) + varint(len(body)) + body


def f_double(field: int, value: float) -> bytes:
    return varint((field << 3) | 1) + struct.pack("<d", value)


def parse_message(buf: bytes):
    """把一段 protobuf 解成 [(field, wire_type, value)]，value 为 bytes/int。

    解析失败时返回已经解出的前缀，便于调试未知字段。
    """
    out = []
    i = 0
    try:
        while i < len(buf):
            key, i = read_varint(buf, i)
            field, wt = key >> 3, key & 7
            if wt == 0:
                value, i = read_varint(buf, i)
            elif wt == 1:
                value, i = buf[i:i + 8], i + 8
            elif wt == 2:
                length, i = read_varint(buf, i)
                value, i = buf[i:i + length], i + length
            elif wt == 5:
                value, i = buf[i:i + 4], i + 4
            else:
                break
            out.append((field, wt, value))
    except (IndexError, ValueError):
        pass
    return out


def get(fields, field, default=None):
    for f, _wt, v in fields:
        if f == field:
            return v
    return default


def get_all(fields, field):
    return [v for f, _wt, v in fields if f == field]


def as_text(v) -> str:
    return v.decode("utf-8", "replace") if isinstance(v, (bytes, bytearray)) else str(v or "")


# ---------------------------------------------------------------- 请求构造

def client_id() -> str:
    return uuid.uuid4().hex


def common_request(cid: str, ts_ms: int, screen=(1170, 2532), scale=3.0) -> bytes:
    """tieba.CommonRequest，字段号见 Protos/CommonRequest.proto。"""
    b = b""
    b += f_varint(1, 2)                    # _client_type
    b += f_str(2, "12.52.1.0")             # _client_version
    b += f_str(3, cid)                     # _client_id
    b += f_str(6, "1020031h")              # from
    b += f_str(7, cid)                     # cuid
    b += f_varint(8, ts_ms)                # _timestamp
    b += f_str(9, "iPhone")                # model
    b += f_varint(12, 1)                   # net_type
    b += f_str(24, "1.0.3")                # pversion
    b += f_str(25, "26.0")                 # _os_version
    b += f_str(26, "Apple")                # brand
    b += f_str(32, cid)                    # cuid_galaxy2
    b += f_varint(37, screen[0])           # scr_w
    b += f_varint(38, screen[1])           # scr_h
    b += f_double(39, scale)               # scr_dip
    b += f_varint(40, 0)                   # q_type
    b += f_varint(41, 0)                   # is_teenager
    b += f_str(62, UA_PB)                  # user_agent
    b += f_varint(63, 1)                   # personalized_rec_switch
    return b


def pb_page_request(tid: int, page: int, sort: int = 1) -> bytes:
    """tieba.pbPage.PbPageRequest，字段号见 Protos/PbPage/PbPageRequest.proto。"""
    ts_ms = int(time.time() * 1000)
    cid = client_id()
    data = b""
    data += f_varint(2, 0)                 # mark
    data += f_varint(4, tid)               # kz = 帖子 tid
    data += f_varint(5, 0)                 # lz = 只看楼主
    data += f_varint(6, sort)              # r  = 排序
    data += f_varint(8, 1)                 # with_floor
    data += f_varint(9, 4)                 # floor_rn
    data += f_varint(13, 15)               # rn = 每页楼层数
    data += f_varint(14, 1170)             # scr_w
    data += f_varint(15, 2532)             # scr_h
    data += f_double(16, 3.0)              # scr_dip
    data += f_varint(17, 2)                # q_type
    data += f_varint(18, page)             # pn
    data += f_msg(25, common_request(cid, ts_ms))  # common
    data += f_varint(56, 0)                # forum_id
    data += f_varint(74, 1)                # floor_sort_type
    data += f_varint(75, 2)                # source_type
    return f_msg(1, data)                  # PbPageRequest.data


def multipart(payload: bytes) -> bytes:
    body = b""
    body += f"--{BOUNDARY}\r\n".encode()
    body += b'Content-Disposition: form-data; name="data"; filename="file"\r\n'
    body += b"Content-Type: application/octet-stream\r\n\r\n"
    body += payload
    body += b"\r\n"
    body += f"--{BOUNDARY}--\r\n".encode()
    return body


# ---------------------------------------------------------------- HTTP

def http(url: str, data: bytes | None = None, headers: dict | None = None,
         timeout: int = 20) -> bytes:
    req = urllib.request.Request(url, data=data, headers=headers or {})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read()
        if resp.headers.get("Content-Encoding") == "gzip":
            raw = gzip.decompress(raw)
        return raw


def sign(params: dict) -> str:
    raw = "".join(f"{k}={v}" for k, v in sorted(params.items()))
    return hashlib.md5((raw + SECRET).encode()).hexdigest().upper()


# ---------------------------------------------------------------- 三个接口

def get_tbs() -> dict:
    raw = http("https://tieba.baidu.com/dc/common/tbs",
               headers={"User-Agent": UA_FORM})
    return json.loads(raw)


def get_threads(kw: str, page: int = 1, rn: int = 30) -> dict:
    """旧版 form 通道，匿名可用，返回 JSON。"""
    params = {
        "_client_version": "12.64.1.1",
        "_client_type": "2",
        "model": "Pixel",
        "net_type": "1",
        "kw": kw,
        "pn": str(page),
        "rn": str(rn),
    }
    params["sign"] = sign(params)
    url = "https://tiebac.baidu.com/c/f/frs/page?" + urllib.parse.urlencode(params)
    return json.loads(http(url, headers={"User-Agent": UA_FORM}))


def get_thread_page(tid: int, page: int = 1, sort: int = 1) -> bytes:
    """新版 pb 通道，返回原始 protobuf。"""
    url = "https://tieba.baidu.com/c/f/pb/page?cmd=302001&format=protobuf"
    body = multipart(pb_page_request(tid, page, sort))
    headers = {
        "Content-Type": f"multipart/form-data; boundary={BOUNDARY}",
        "User-Agent": UA_PB,
        "Accept-Encoding": "identity",
    }
    return http(url, data=body, headers=headers)


# ---------------------------------------------------------------- 响应解析

def decode_page(raw: bytes) -> dict:
    top = parse_message(raw)
    err = parse_message(get(top, 1) or b"")
    error = {
        "code": get(err, 1, 0),
        "msg": as_text(get(err, 2, b"")),
        "user_msg": as_text(get(err, 3, b"")),
    }
    data = parse_message(get(top, 2) or b"")
    forum_fields = parse_message(get(data, 2) or b"")
    page_fields = parse_message(get(data, 3) or b"")
    thread_fields = parse_message(get(data, 8) or b"")

    # 楼层里的 author 只带 id，昵称在 user_list(field 13) 里，需要自己 join
    users = {}
    for blob in get_all(data, 13):
        u = parse_message(blob)
        uid = get(u, 2, 0)
        users[uid] = as_text(get(u, 4, b"")) or as_text(get(u, 3, b""))

    posts = []
    for blob in get_all(data, 6):
        p = parse_message(blob)
        author = parse_message(get(p, 23) or b"")
        contents = []
        for cb in get_all(p, 5):
            c = parse_message(cb)
            contents.append({
                "type": get(c, 1, 0),
                "text": as_text(get(c, 2, b"")),
                "src": as_text(get(c, 4, b"")),
                "big_src": as_text(get(c, 6, b"")),
            })
        posts.append({
            "pid": get(p, 1, 0),
            "floor": get(p, 3, 0),
            "time": get(p, 4, 0),
            "author_id": get(p, 19, 0),
            "author": as_text(get(author, 4, b"")) or as_text(get(author, 3, b""))
                      or users.get(get(p, 19, 0), ""),
            "content": contents,
            "sub_post_number": get(p, 13, 0),
            "tid": get(p, 46, 0),
        })

    return {
        "error": error,
        "forum": {"id": get(forum_fields, 1, 0), "name": as_text(get(forum_fields, 2, b""))},
        "page": {
            "current": get(page_fields, 3, 0),
            "total": get(page_fields, 5, 0),
            "has_more": get(page_fields, 6, 0),
        },
        "thread": {
            "id": get(thread_fields, 1, 0),
            "title": as_text(get(thread_fields, 3, b"")),
            "reply_num": get(thread_fields, 4, 0),
            "view_num": get(thread_fields, 5, 0),
        },
        "posts": posts,
    }


def join_text(content) -> str:
    return "".join(c["text"] for c in content).strip()


# ---------------------------------------------------------------- CLI

def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 1
    cmd = argv[1]

    if cmd == "tbs":
        print(json.dumps(get_tbs(), ensure_ascii=False))
        return 0

    if cmd == "forum":
        kw = argv[2]
        page = int(argv[3]) if len(argv) > 3 else 1
        data = get_threads(kw, page)
        threads = data.get("thread_list") or []
        print(f"吧: {kw}  第 {page} 页  共 {len(threads)} 帖  error={data.get('error_code')}")
        for t in threads[:12]:
            flag = "置顶" if t.get("is_top") else ("精品" if t.get("is_good") else "    ")
            print(f"  [{flag}] {t.get('title', '')[:40]:<42} 回复 {t.get('reply_num', 0):>6}  "
                  f"tid={t.get('tid')}")
        return 0

    if cmd in ("thread", "dump"):
        tid = int(argv[2])
        page = int(argv[3]) if len(argv) > 3 else 1
        raw = get_thread_page(tid, page)
        if cmd == "dump":
            def walk(fields, depth=0):
                if depth > 6:
                    print("  " * depth + "...")
                    return
                for f, wt, v in fields:
                    if wt == 2 and v and any(32 <= b < 127 for b in v[:8]):
                        preview = as_text(v)[:60]
                        print("  " * depth + f"{f}: {preview!r}")
                    elif wt == 2:
                        print("  " * depth + f"{f}: <{len(v)} bytes>")
                        walk(parse_message(v), depth + 1)
                    else:
                        print("  " * depth + f"{f}: {v}")
            walk(parse_message(raw))
            return 0

        result = decode_page(raw)
        err = result["error"]
        print(f"tid={tid} page={page}  forum={result['forum']['name']}  "
              f"title={result['thread']['title']!r}")
        print(f"error={{'code': {err['code']}, 'msg': {err['msg']!r}}}  "
              f"楼层数={len(result['posts'])}  总页数={result['page']['total']}")
        for p in result["posts"]:
            text = join_text(p["content"])
            imgs = sum(1 for c in p["content"] if c["type"] == 3 or c["src"])
            print(f"  #{p['floor']:<4} {p['author'][:16]:<18} 图片 {imgs}  "
                  f"楼中楼 {p['sub_post_number']:<4} {text[:60]}")
        return 0

    print("unknown command:", cmd)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
