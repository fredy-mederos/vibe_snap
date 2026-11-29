import CoreGraphics
import Testing
@testable import SnapDomain

/// A 3440 × 1440 ultrawide with a 33 pt menu bar; the Dock hidden.
let wide = Display(frame: CGRect(x: 0, y: 0, width: 3440, height: 1440),
                   visibleFrame: CGRect(x: 0, y: 0, width: 3440, height: 1407))
/// A 1512 × 982 laptop display to the right of `wide`, bottoms aligned.
let laptop = Display(frame: CGRect(x: 3440, y: 0, width: 1512, height: 982),
                     visibleFrame: CGRect(x: 3440, y: 70, width: 1512, height: 879))

@Suite struct ZoneDetectorTests {
    let detector = ZoneDetector()

    @Test func sideEdgesSnapToSideColumns() {
        #expect(detector.hit(at: CGPoint(x: 0, y: 700), displays: [wide])?.zone == Zone(.left))
        #expect(detector.hit(at: CGPoint(x: 3439, y: 700), displays: [wide])?.zone == Zone(.right))
        #expect(detector.hit(at: CGPoint(x: 3440, y: 700), displays: [wide])?.zone == Zone(.right))
    }

    @Test func topEdgeSnapsToTheCenter() {
        let hit = detector.hit(at: CGPoint(x: 1720, y: 1440), displays: [wide])
        #expect(hit?.zone == Zone(.center))
        #expect(hit?.edge == .top)
    }

    @Test func cornersSnapToHalves() {
        // Along the top and bottom edges, near the corners.
        #expect(detector.hit(at: CGPoint(x: 100, y: 1439), displays: [wide])?.zone == Zone(.left, .top))
        #expect(detector.hit(at: CGPoint(x: 3300, y: 1439), displays: [wide])?.zone == Zone(.right, .top))
        #expect(detector.hit(at: CGPoint(x: 100, y: 0), displays: [wide])?.zone == Zone(.left, .bottom))
        #expect(detector.hit(at: CGPoint(x: 3300, y: 1), displays: [wide])?.zone == Zone(.right, .bottom))
        // Along the side edges, near the corners.
        #expect(detector.hit(at: CGPoint(x: 0, y: 1300), displays: [wide])?.zone == Zone(.left, .top))
        #expect(detector.hit(at: CGPoint(x: 0, y: 100), displays: [wide])?.zone == Zone(.left, .bottom))
    }

    @Test func middleOfTheBottomAndInsideDoNothing() {
        #expect(detector.hit(at: CGPoint(x: 1720, y: 0), displays: [wide]) == nil)
        #expect(detector.hit(at: CGPoint(x: 1720, y: 700), displays: [wide]) == nil)
        #expect(detector.hit(at: CGPoint(x: 5, y: 700), displays: [wide]) == nil)
    }

    @Test func edgesBetweenDisplaysDontSnap() {
        let displays = [wide, laptop]
        #expect(detector.hit(at: CGPoint(x: 3439, y: 500), displays: displays) == nil)
        #expect(detector.hit(at: CGPoint(x: 3440, y: 500), displays: displays) == nil)
        // The laptop's top is lower than the wide display's, so above it there's nothing: an outer edge.
        #expect(detector.hit(at: CGPoint(x: 4200, y: 982), displays: displays)?.zone == Zone(.center))
        #expect(detector.hit(at: CGPoint(x: 4952, y: 500), displays: displays)?.zone == Zone(.right))
        #expect(detector.hit(at: CGPoint(x: 4952, y: 500), displays: displays)?.displayIndex == 1)
        // Where the wide display rises above the laptop, its right edge is an outer one.
        #expect(detector.hit(at: CGPoint(x: 3440, y: 1200), displays: displays)?.zone == Zone(.right, .full))
    }
}

@Suite struct SnapLayoutTests {
    let layout = SnapLayout()

    @Test func framesFillTheVisibleArea() {
        let visible = wide.visibleFrame
        #expect(layout.frame(zone: Zone(.left), span: 4, in: visible) == CGRect(x: 0, y: 0, width: 1147, height: 1407))
        #expect(layout.frame(zone: Zone(.right), span: 4, in: visible) == CGRect(x: 2293, y: 0, width: 1147, height: 1407))
        #expect(layout.frame(zone: Zone(.center), span: 4, in: visible) == CGRect(x: 1147, y: 0, width: 1147, height: 1407))
        #expect(layout.frame(zone: Zone(.left, .top), span: 6, in: visible) == CGRect(x: 0, y: 703, width: 1720, height: 704))
        #expect(layout.frame(zone: Zone(.left, .bottom), span: 6, in: visible) == CGRect(x: 0, y: 0, width: 1720, height: 703))
    }

    @Test func framesStayOnTheirDisplay() {
        let frame = layout.frame(zone: Zone(.right, .top), span: 6, in: laptop.visibleFrame)
        #expect(frame.maxX == laptop.visibleFrame.maxX)
        #expect(frame.maxY == laptop.visibleFrame.maxY)
        #expect(laptop.visibleFrame.contains(frame))
    }

    @Test func widthsAreClampedPerColumn() {
        #expect(layout.target(zone: Zone(.left), span: 20, displayIndex: 0, display: wide).width.description == "3/4")
        #expect(layout.target(zone: Zone(.center), span: 20, displayIndex: 0, display: wide).width.description == "Full width")
        #expect(layout.target(zone: Zone(.right), span: 0, displayIndex: 0, display: wide).width.description == "1/6")
    }

    @Test func labelsReduceTheFraction() {
        func label(_ span: Int) -> String {
            layout.target(zone: Zone(.center), span: span, displayIndex: 0, display: wide).width.description
        }
        #expect(label(2) == "1/6")
        #expect(label(3) == "1/4")
        #expect(label(4) == "1/3")
        #expect(label(5) == "5/12")
        #expect(label(6) == "1/2")
        #expect(label(8) == "2/3")
        #expect(label(9) == "3/4")
        #expect(label(12) == "Full width")
    }
}

@Suite struct SnapSessionTests {
    @Test func touchingTheLeftEdgeShowsAThird() {
        var session = SnapSession()
        #expect(session.pointerMoved(to: CGPoint(x: 400, y: 700), deltaX: -20, displays: [wide]) == nil)
        let target = session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: -30, displays: [wide])
        #expect(target?.zone == Zone(.left))
        #expect(target?.width.description == "1/3")
        #expect(target?.frame == CGRect(x: 0, y: 0, width: 1147, height: 1407))
    }

    @Test func pullingAwayWidensAndPushingNarrows() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: -10, displays: [wide])
        // Pull 140 pt to the right: two more columns, a half.
        for x in stride(from: 10, through: 140, by: 10) {
            session.pointerMoved(to: CGPoint(x: CGFloat(x), y: 700), deltaX: 10, displays: [wide])
        }
        #expect(session.target?.width.description == "1/2")
        #expect(session.target?.width.description == "1/2")
        // Back to the edge, then push 140 pt into it: the pointer stays at 0, the mouse keeps reporting movement.
        for x in stride(from: 130, through: 0, by: -10) {
            session.pointerMoved(to: CGPoint(x: CGFloat(x), y: 700), deltaX: -10, displays: [wide])
        }
        #expect(session.target?.width.description == "1/3")
        for _ in 0..<14 { session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: -10, displays: [wide]) }
        #expect(session.target?.width.description == "1/6")
    }

    @Test func pushingPastTheNarrowestDoesntPileUp() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: 0, displays: [wide])
        for _ in 0..<100 { session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: -50, displays: [wide]) }
        #expect(session.target?.width.description == "1/6")
        // One column's worth back out widens right away.
        session.pointerMoved(to: CGPoint(x: 70, y: 700), deltaX: 70, displays: [wide])
        #expect(session.target?.width.description == "1/4")
    }

    @Test func theRightColumnWidensToTheLeft() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 3440, y: 700), deltaX: 20, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 3300, y: 700), deltaX: -140, displays: [wide])
        #expect(session.target?.zone == Zone(.right))
        #expect(session.target?.width.description == "1/2")
        #expect(session.target?.frame.maxX == 3440)
        session.pointerMoved(to: CGPoint(x: 3440, y: 700), deltaX: 140, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 3440, y: 700), deltaX: 70, displays: [wide])
        #expect(session.target?.width.description == "1/4")
    }

    @Test func theCenterWidensToTheRightUpToTheFullWidth() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 1720, y: 1440), deltaX: 0, displays: [wide])
        #expect(session.target?.zone == Zone(.center))
        session.pointerMoved(to: CGPoint(x: 1860, y: 1440), deltaX: 140, displays: [wide])
        #expect(session.target?.width.description == "1/2")
        #expect(session.target?.frame.midX == 1720)
        session.pointerMoved(to: CGPoint(x: 3000, y: 1440), deltaX: 2000, displays: [wide])
        #expect(session.target?.width.description == "Full width")
        #expect(session.target?.frame == wide.visibleFrame)
        // Moving left along the top edge narrows it, without switching to the left column's corner.
        session.pointerMoved(to: CGPoint(x: 100, y: 1440), deltaX: -560, displays: [wide])
        #expect(session.target?.zone == Zone(.center))
        #expect(session.target?.width.description == "1/3")
    }

    @Test func slidingAlongTheEdgeIntoACornerKeepsTheWidth() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: 0, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 70, y: 700), deltaX: 70, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 70, y: 1400), deltaX: 0, displays: [wide])
        #expect(session.target?.zone == Zone(.left, .top))
        #expect(session.target?.width.description == "5/12")
        session.pointerMoved(to: CGPoint(x: 70, y: 20), deltaX: 0, displays: [wide])
        #expect(session.target?.zone == Zone(.left, .bottom))
    }

    @Test func movingWellAwayDropsThePreview() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: 0, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 400, y: 700), deltaX: 400, displays: [wide])
        #expect(session.target != nil)
        session.pointerMoved(to: CGPoint(x: 430, y: 700), deltaX: 30, displays: [wide])
        #expect(session.target == nil)

        session.pointerMoved(to: CGPoint(x: 1720, y: 1440), deltaX: 0, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 1720, y: 1300), deltaX: 0, displays: [wide])
        #expect(session.target?.zone == Zone(.center))
        session.pointerMoved(to: CGPoint(x: 1720, y: 1270), deltaX: 0, displays: [wide])
        #expect(session.target == nil)
    }

    @Test func aNewPreviewStartsAtAThirdAgain() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: 0, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 300, y: 700), deltaX: 300, displays: [wide])
        session.pointerMoved(to: CGPoint(x: 900, y: 700), deltaX: 600, displays: [wide])
        #expect(session.target == nil)
        session.pointerMoved(to: CGPoint(x: 0, y: 700), deltaX: -900, displays: [wide])
        #expect(session.target?.width.description == "1/3")
    }

    @Test func movingToAnotherDisplayDropsThePreview() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 4952, y: 500), deltaX: 0, displays: [wide, laptop])
        #expect(session.target?.displayIndex == 1)
        session.pointerMoved(to: CGPoint(x: 3400, y: 500), deltaX: -1552, displays: [wide, laptop])
        #expect(session.target == nil)
    }
}

@Suite struct ScreenCoordinatesTests {
    @Test func flipsAroundTheMainDisplay() {
        let coordinates = ScreenCoordinates(mainDisplayHeight: 1440)
        #expect(coordinates.flipped(CGPoint(x: 10, y: 1440)) == CGPoint(x: 10, y: 0))
        // A window at the top of the main display, below the menu bar.
        let cocoa = CGRect(x: 0, y: 0, width: 1147, height: 1407)
        #expect(coordinates.flipped(cocoa) == CGRect(x: 0, y: 33, width: 1147, height: 1407))
        #expect(coordinates.flipped(coordinates.flipped(cocoa)) == cocoa)
    }
}

@Suite struct ZoneNameTests {
    @Test func namesRoundTrip() {
        for column in Column.allCases {
            for band in Band.allCases {
                let zone = Zone(column, band)
                #expect(Zone(name: zone.description) == zone)
            }
        }
        #expect(Zone(name: "middle") == nil)
        #expect(Zone(name: "left-side") == nil)
    }
}

@Suite struct NeighborTests {
    let rightThird = CGRect(x: 2293, y: 0, width: 1147, height: 1407)
    let leftThird = CGRect(x: 0, y: 0, width: 1147, height: 1407)
    let centerThird = CGRect(x: 1147, y: 0, width: 1146, height: 1407)

    func start(_ column: Column, among windows: [CGRect]) -> SnapTarget {
        let neighbors = NeighborFinder().neighbors(for: column, on: wide, among: windows)
        let plan = ColumnPlan(column: column, display: wide, displayIndex: 0, neighbors: neighbors)
        return plan.target(widthIndex: plan.startIndex, band: .full)
    }

    @Test func theCenterAttachesToTheWindowOnTheRight() {
        let target = start(.center, among: [rightThird])
        #expect(target.frame == CGRect(x: 1146, y: 0, width: 1147, height: 1407))
        #expect(target.isAttached)
        #expect(target.width.description == "1/3")
    }

    @Test func theCenterFillsTheGapBetweenTwoWindows() {
        let left = CGRect(x: 0, y: 0, width: 860, height: 1407)
        let target = start(.center, among: [left, rightThird])
        #expect(target.frame == CGRect(x: 860, y: 0, width: 1433, height: 1407))
        #expect(target.isAttached)
        #expect(target.width.description == "5/12")
    }

    @Test func sideColumnsFillUpToTheirNeighbor() {
        #expect(start(.left, among: [centerThird, rightThird]).frame == CGRect(x: 0, y: 0, width: 1147, height: 1407))
        #expect(start(.left, among: [rightThird]).width.description == "2/3")
        #expect(start(.right, among: [leftThird]).width.description == "2/3")
        #expect(start(.right, among: [leftThird]).frame.minX == 1147)
    }

    @Test func aGapOffTheGridGetsItsOwnWidth() {
        let right = CGRect(x: 1900, y: 0, width: 1540, height: 1407)
        let neighbors = NeighborFinder().neighbors(for: .left, on: wide, among: [right])
        let plan = ColumnPlan(column: .left, display: wide, displayIndex: 0, neighbors: neighbors)
        let fit = plan.target(widthIndex: plan.startIndex, band: .full)
        #expect(fit.width.description == "Fit")
        #expect(fit.frame.width == 1900)
        #expect(plan.target(widthIndex: plan.startIndex - 1, band: .full).width.description == "1/2")
        #expect(plan.target(widthIndex: plan.startIndex + 1, band: .full).width.description == "7/12")
    }

    @Test func windowsThatArentPlacedInColumnsAreIgnored() {
        let floating = CGRect(x: 542, y: 0, width: 2463, height: 1312)
        let maximized = CGRect(x: 0, y: 0, width: 3440, height: 1407)
        let short = CGRect(x: 2293, y: 900, width: 1147, height: 300)
        for column in Column.allCases {
            #expect(NeighborFinder().neighbors(for: column, on: wide, among: [floating, maximized, short]) == Neighbors())
        }
    }

    @Test func aChainOfWindowsFromTheSideCounts() {
        // The center window isn't against a side, but it touches the right one, which is.
        #expect(NeighborFinder().placedColumns(among: [centerThird, rightThird], in: wide.visibleFrame).count == 2)
        #expect(NeighborFinder().placedColumns(among: [centerThird], in: wide.visibleFrame).isEmpty)
    }

    @Test func theCenterAttachedOnTheRightWidensToTheLeft() {
        // Its left edge is the free one, so it follows the pointer: left is wider, right narrower.
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 1720, y: 1440), deltaX: 0, displays: [wide]) { [rightThird] }
        session.pointerMoved(to: CGPoint(x: 1580, y: 1440), deltaX: -140, displays: [wide]) { [] }
        #expect(session.target?.width.description == "1/2")
        #expect(session.target?.frame.maxX == 2293)
        session.pointerMoved(to: CGPoint(x: 1860, y: 1440), deltaX: 280, displays: [wide]) { [] }
        #expect(session.target?.width.description == "1/6")
        #expect(session.target?.frame.maxX == 2293)
    }

    @Test func theCenterAttachedOnTheLeftWidensToTheRight() {
        var session = SnapSession()
        session.pointerMoved(to: CGPoint(x: 1720, y: 1440), deltaX: 0, displays: [wide]) { [leftThird] }
        session.pointerMoved(to: CGPoint(x: 1860, y: 1440), deltaX: 140, displays: [wide]) { [] }
        #expect(session.target?.width.description == "1/2")
        #expect(session.target?.frame.minX == 1147)
        session.pointerMoved(to: CGPoint(x: 1580, y: 1440), deltaX: -280, displays: [wide]) { [] }
        #expect(session.target?.width.description == "1/6")
    }

    @Test func theWiderDirectionFollowsTheFreeEdge() {
        func direction(_ column: Column, _ neighbors: Neighbors) -> CGFloat {
            ColumnPlan(column: column, display: wide, displayIndex: 0, neighbors: neighbors).widerDirection
        }
        #expect(direction(.left, Neighbors(rightEdge: 2293)) == 1)
        #expect(direction(.right, Neighbors(leftEdge: 1147)) == -1)
        #expect(direction(.center, Neighbors()) == 1)
        #expect(direction(.center, Neighbors(leftEdge: 1147)) == 1)
        #expect(direction(.center, Neighbors(rightEdge: 2293)) == -1)
        #expect(direction(.center, Neighbors(leftEdge: 860, rightEdge: 2293)) == 1)
    }
}

@Suite struct WindowGapTests {
    var rules: SnapRules {
        var rules = SnapRules()
        rules.windowGap = 10
        return rules
    }

    func start(_ column: Column, band: Band = .full, among windows: [CGRect] = []) -> SnapTarget {
        let neighbors = NeighborFinder(rules: rules).neighbors(for: column, on: wide, among: windows)
        let plan = ColumnPlan(column: column, display: wide, displayIndex: 0, neighbors: neighbors, rules: rules)
        return plan.target(widthIndex: plan.startIndex, band: band)
    }

    @Test func aWindowKeepsAGapFromTheScreensEdges() {
        // Cells are thirds of 3430 pt (the visible width less half a gap each side); the window is 5 pt inside.
        #expect(start(.left).frame == CGRect(x: 10, y: 10, width: 1133, height: 1387))
        #expect(start(.right).frame.maxX == 3430)
        #expect(start(.left).width.description == "1/3")
    }

    @Test func halvesKeepAGapBetweenThem() {
        let top = start(.left, band: .top).frame
        let bottom = start(.left, band: .bottom).frame
        #expect(top.minY - bottom.maxY == 10)
        #expect(top.maxY == 1397)
        #expect(bottom.minY == 10)
    }

    @Test func aWindowAttachesAGapAwayFromItsNeighbor() {
        let right = start(.right).frame
        let center = start(.center, among: [right])
        #expect(center.isAttached)
        #expect(right.minX - center.frame.maxX == 10)
        let left = start(.left, among: [center.frame, right])
        #expect(center.frame.minX - left.frame.maxX == 10)
        #expect(left.frame.minX == 10)
    }

    @Test func noGapLeavesFramesAsTheyWere() {
        let plan = ColumnPlan(column: .left, display: wide, displayIndex: 0)
        #expect(plan.target(widthIndex: plan.startIndex, band: .full).frame
            == CGRect(x: 0, y: 0, width: 1147, height: 1407))
    }
}
