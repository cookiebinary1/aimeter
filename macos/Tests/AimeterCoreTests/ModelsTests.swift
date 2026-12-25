import XCTest
@testable import AimeterCore

final class ModelsTests: XCTestCase {
    private let json = Data("""
    [
      {"provider": "Codex", "note": "plus", "cost": "$20", "gauges": [
        {"label": "5h", "used": 37, "resets_at": "2026-12-25T19:00:00+01:00",
         "resets_in": "1h", "window": "5h0m0s"}]},
      {"provider": "Meshy", "gauges": [{"label": "credits", "used": -1, "detail": "3860 left"}]},
      {"provider": "Z.AI", "error": "HTTP 401", "gauges": []}
    ]
    """.utf8)

    func testDecodesCLIOutput() throws {
        let panels = try Panel.decodeList(json)
        XCTAssertEqual(panels.map(\.provider), ["Codex", "Meshy", "Z.AI"])
        XCTAssertNil(panels[1].gauges[0].percent)
        XCTAssertEqual(panels[2].error, "HTTP 401")
        XCTAssertEqual(highestUsage(panels), 37)
    }

    func testWindowProgress() throws {
        let gauge = try Panel.decodeList(json)[0].gauges[0]
        let now = ISO8601DateFormatter().date(from: "2026-12-25T17:00:00Z")!
        XCTAssertEqual(gauge.resetText(now: now), "resets in 1h 00m")
        XCTAssertEqual(try XCTUnwrap(gauge.elapsedPercent(now: now)), 80, accuracy: 0.001)
        XCTAssertEqual(gauge.resetText(now: now.addingTimeInterval(3600)), "resets now")
    }

    func testFormatDuration() {
        XCTAssertEqual(formatDuration(59), "0m")
        XCTAssertEqual(formatDuration(47 * 3600 + 120), "47h 02m")
        XCTAssertEqual(formatDuration(153 * 3600), "6d 9h")
    }

    func testParseGoDuration() {
        XCTAssertEqual(parseGoDuration("168h0m0s"), 604_800)
        XCTAssertEqual(parseGoDuration("1m30.5s"), 90.5)
        XCTAssertNil(parseGoDuration("5"))
        XCTAssertNil(parseGoDuration("10ms"))
        XCTAssertNil(parseGoDuration(""))
    }

    func testLevels() {
        XCTAssertEqual([49.9, 50, 75, 90].map(Level.init(percent:)), [.ok, .elevated, .high, .critical])
    }
}
