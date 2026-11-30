import Foundation

/// 最小 protobuf 编码器：只覆盖贴吧协议用到的 varint / length-delimited / double。
/// 字段号来自 `Protos/*.proto`（从贴吧 Android 客户端提取），见 tieba_proto/README.md。
struct ProtoWriter {
    private(set) var data = Data()

    mutating func varint(_ value: UInt64) {
        var v = value
        while v >= 0x80 {
            data.append(UInt8(v & 0x7F) | 0x80)
            v >>= 7
        }
        data.append(UInt8(v))
    }

    mutating func field(_ number: Int, varint value: UInt64) {
        varint(UInt64(number << 3))
        varint(value)
    }

    mutating func field(_ number: Int, string: String) {
        guard !string.isEmpty else { return }
        let body = Data(string.utf8)
        varint(UInt64((number << 3) | 2))
        varint(UInt64(body.count))
        data.append(body)
    }

    mutating func field(_ number: Int, bytes: Data) {
        varint(UInt64((number << 3) | 2))
        varint(UInt64(bytes.count))
        data.append(bytes)
    }

    mutating func field(_ number: Int, double value: Double) {
        varint(UInt64((number << 3) | 1))
        var little = value.bitPattern.littleEndian
        let raw = withUnsafeBytes(of: &little) { Array($0) }
        data.append(contentsOf: raw)
    }
}

struct ProtoField {
    let number: Int
    let wireType: Int
    let varint: UInt64?
    let bytes: Data?
}

enum ProtoReader {
    /// 解析失败时返回已经读出来的前缀，方便排查未知字段。
    static func parse(_ data: Data) -> [ProtoField] {
        let bytes = [UInt8](data)
        var index = 0
        var fields: [ProtoField] = []

        func readVarint() -> UInt64? {
            var result: UInt64 = 0
            var shift: UInt64 = 0
            while index < bytes.count {
                let byte = bytes[index]
                index += 1
                result |= UInt64(byte & 0x7F) << shift
                if byte & 0x80 == 0 { return result }
                shift += 7
                if shift > 63 { return nil }
            }
            return nil
        }

        while index < bytes.count {
            guard let key = readVarint() else { break }
            let number = Int(key >> 3)
            let wireType = Int(key & 0x07)
            switch wireType {
            case 0:
                guard let value = readVarint() else { return fields }
                fields.append(ProtoField(number: number, wireType: wireType, varint: value, bytes: nil))
            case 1:
                guard index + 8 <= bytes.count else { return fields }
                fields.append(ProtoField(number: number, wireType: wireType, varint: nil, bytes: Data(bytes[index..<index + 8])))
                index += 8
            case 2:
                guard let length = readVarint() else { return fields }
                let count = Int(length)
                guard index + count <= bytes.count else { return fields }
                fields.append(ProtoField(number: number, wireType: wireType, varint: nil, bytes: Data(bytes[index..<index + count])))
                index += count
            case 5:
                guard index + 4 <= bytes.count else { return fields }
                fields.append(ProtoField(number: number, wireType: wireType, varint: nil, bytes: Data(bytes[index..<index + 4])))
                index += 4
            default:
                return fields
            }
        }
        return fields
    }
}

extension Array where Element == ProtoField {
    func first(_ number: Int) -> ProtoField? {
        first(where: { $0.number == number })
    }

    func all(_ number: Int) -> [ProtoField] {
        filter { $0.number == number }
    }

    func uint(_ number: Int) -> UInt64 {
        first(number)?.varint ?? 0
    }

    func int(_ number: Int) -> Int {
        Int(uint(number))
    }

    func string(_ number: Int) -> String {
        guard let data = first(number)?.bytes else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    func message(_ number: Int) -> [ProtoField] {
        guard let data = first(number)?.bytes else { return [] }
        return ProtoReader.parse(data)
    }

    func messages(_ number: Int) -> [[ProtoField]] {
        all(number).compactMap { $0.bytes }.map { ProtoReader.parse($0) }
    }
}
