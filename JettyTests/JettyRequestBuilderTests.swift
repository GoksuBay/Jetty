//
//  JettyRequestBuilderTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyRequestBuilderTests: XCTestCase {
    func testKeepsExistingBody() {
        var request = URLRequest(url: URL(string: "https://example.com/flights")!)
        request.httpMethod = "POST"
        request.httpBody = Data("{\"a\":1}".utf8)

        let prepared = JettyRequestBuilder.prepared(request)
        XCTAssertEqual(prepared.httpBody, Data("{\"a\":1}".utf8))
        XCTAssertNil(prepared.httpBodyStream)
        XCTAssertEqual(prepared.httpMethod, "POST")
    }

    func testReadsStreamIntoBody() {
        var request = URLRequest(url: URL(string: "https://example.com/flights")!)
        request.httpBodyStream = InputStream(data: Data("payload".utf8))

        let prepared = JettyRequestBuilder.prepared(request)
        XCTAssertEqual(prepared.httpBody, Data("payload".utf8))
        XCTAssertNil(prepared.httpBodyStream)
    }

    func testPreviewMarksTruncatedText() {
        let data = Data(repeating: 65, count: JettyLimits.maxCapturedBytes + 10)
        let preview = JettyBodyPreview.string(from: data)
        XCTAssertTrue(preview?.hasSuffix("\n… truncated") == true)
        XCTAssertEqual(preview?.hasPrefix("A") == true, true)
    }

    func testPreviewReturnsNilForEmptyBody() {
        XCTAssertNil(JettyBodyPreview.string(from: nil))
        XCTAssertNil(JettyBodyPreview.string(from: Data()))
    }
}
