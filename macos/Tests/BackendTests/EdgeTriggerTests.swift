import Testing
import Foundation
import CoreGraphics
@testable import WorklogCore

private let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
private let side = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

@Suite struct EdgeTriggerTests {
    @Test func singleScreenEdges() {
        #expect(edgeSide(at: CGPoint(x: 0, y: 450), screens: [main]) == .left)
        #expect(edgeSide(at: CGPoint(x: 1439.5, y: 450), screens: [main]) == .right)
        #expect(edgeSide(at: CGPoint(x: 0, y: 30), screens: [main]) == nil)
        #expect(edgeSide(at: CGPoint(x: 0, y: 880), screens: [main]) == nil)
        #expect(edgeSide(at: CGPoint(x: 700, y: 450), screens: [main]) == nil)
    }

    @Test func twoMonitorsOnlyOuterEdges() {
        let s = [main, side]
        #expect(edgeSide(at: CGPoint(x: 1439.5, y: 450), screens: s) == nil)
        #expect(edgeSide(at: CGPoint(x: 3359.5, y: 500), screens: s) == .right)
        #expect(edgeSide(at: CGPoint(x: 0, y: 450), screens: s) == .left)
    }

    @Test func dwellFiresOncePerVisit() {
        var t = EdgeTrigger()
        let p = CGPoint(x: 0, y: 450), away = CGPoint(x: 700, y: 450)
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 0); #expect(r == nil) }
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 0.29); #expect(r == nil) }
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 0.30); #expect(r == .left) }
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 0.5); #expect(r == nil) }
        do { let r = t.update(point: away, screens: [main], buttonsDown: false, now: 0.6); #expect(r == nil) }
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 0.7); #expect(r == nil) }
        do { let r = t.update(point: p, screens: [main], buttonsDown: false, now: 1.0); #expect(r == .left) }
    }

    @Test func buttonDownNeverFires() {
        var t = EdgeTrigger()
        let p = CGPoint(x: 0, y: 450)
        for i in 0...20 {
            do { let r = t.update(point: p, screens: [main], buttonsDown: true, now: Double(i) * 0.05); #expect(r == nil) }
        }
    }

    @Test func autoHide() {
        var h = AutoHide()
        do { let r = h.update(mouseInside: true, isTyping: false, now: 0); #expect(!r) }
        do { let r = h.update(mouseInside: false, isTyping: false, now: 0); #expect(!r) }
        do { let r = h.update(mouseInside: false, isTyping: false, now: 0.49); #expect(!r) }
        do { let r = h.update(mouseInside: false, isTyping: false, now: 0.5); #expect(r) }

        var typing = AutoHide()
        do { let r = typing.update(mouseInside: false, isTyping: true, now: 0); #expect(!r) }
        do { let r = typing.update(mouseInside: false, isTyping: true, now: 5.0); #expect(!r) }

        var back = AutoHide()
        do { let r = back.update(mouseInside: false, isTyping: false, now: 0); #expect(!r) }
        do { let r = back.update(mouseInside: true, isTyping: false, now: 0.3); #expect(!r) }
        do { let r = back.update(mouseInside: false, isTyping: false, now: 0.4); #expect(!r) }
        do { let r = back.update(mouseInside: false, isTyping: false, now: 0.6); #expect(!r) }
    }

    @Test func autoHideResetClearsCountdown() {
        var h = AutoHide()
        do { let r = h.update(mouseInside: false, isTyping: false, now: 0); #expect(!r) }
        do { let r = h.update(mouseInside: false, isTyping: false, now: 0.5); #expect(r) }
        h.reset()
        do { let r = h.update(mouseInside: false, isTyping: false, now: 10.0); #expect(!r) }
        do { let r = h.update(mouseInside: false, isTyping: false, now: 10.5); #expect(r) }
    }
}
