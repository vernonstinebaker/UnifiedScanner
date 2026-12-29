import Foundation
import Testing
@testable import UnifiedScanner

@Suite("UTF8Decode")
struct UTF8DecodeTests {
    @Test func `Decodes valid C strings and buffers`() throws {
        let valid: [CChar] = Array("hello world\0".utf8CString)
        let decoded = try valid.withUnsafeBufferPointer { ptr -> String? in
            try decodeCString(#require(ptr.baseAddress), context: "valid")
        }
        #expect(decoded == "hello world")

        var buffer: [CChar] = Array("test buffer\0".utf8CString)
        #expect(decodeBuffer(&buffer, context: "buffer") == "test buffer")

        let empty: [CChar] = [0]
        let emptyDecoded = try empty.withUnsafeBufferPointer { ptr -> String? in
            try decodeCString(#require(ptr.baseAddress), context: "empty")
        }
        #expect(emptyDecoded?.isEmpty == true)
    }

    @Test func `Returns nil for invalid UTF-8 sequences`() throws {
        let invalid: [CChar] = [CChar(bitPattern: 0xFF), CChar(bitPattern: 0xFE), CChar(bitPattern: 0x80), 0]
        let result = try invalid.withUnsafeBufferPointer { ptr -> String? in
            try decodeCString(#require(ptr.baseAddress), context: "invalid")
        }
        #expect(result == nil)

        var badBuffer: [CChar] = [CChar(bitPattern: 0xFF), CChar(bitPattern: 0x80), 0]
        #expect(decodeBuffer(&badBuffer, context: "bad buffer") == nil)
    }
}
