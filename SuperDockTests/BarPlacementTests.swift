import CoreGraphics
import Testing

// Numbers from a real 1710×1107 MacBook screen with a bottom Dock (tilesize 65).
private let screen = CGRect(x: 0, y: 0, width: 1710, height: 1107)
private let visible = CGRect(x: 0, y: 0, width: 1710, height: 1073)
private let bottomDock = CGRect(x: 314, y: 0, width: 1082, height: 85)

@Test func flipsAXToAppKit() {
    let axRect = CGRect(x: 314, y: 1022, width: 1082, height: 85)
    #expect(BarPlacement.appKitRect(fromAX: axRect, primaryScreenHeight: 1107) == bottomDock)
}

@Test func autoHiddenDockIsNotShowing() {
    // Auto-hide parks the Dock at AX y = screen height, i.e. just below the screen.
    let hidden = BarPlacement.appKitRect(fromAX: CGRect(x: 314, y: 1107, width: 1082, height: 85), primaryScreenHeight: 1107)
    #expect(!BarPlacement.isShowing(hidden, on: screen))
    #expect(BarPlacement.isShowing(bottomDock, on: screen))
    // Mid-slide still counts as showing, so the bar slides along with it.
    #expect(BarPlacement.isShowing(bottomDock.offsetBy(dx: 0, dy: -60), on: screen))
}

@Test func dockOnSecondScreen() {
    let external = CGRect(x: 1710, y: 0, width: 2560, height: 1440)
    let dock = CGRect(x: 2500, y: 0, width: 900, height: 85)
    #expect(!BarPlacement.isShowing(dock, on: screen))
    #expect(BarPlacement.isShowing(dock, on: external))
}

@Test func orientationFromGeometry() {
    #expect(BarPlacement.orientation(of: bottomDock, in: visible) == .bottom)
    #expect(BarPlacement.orientation(of: CGRect(x: 0, y: 200, width: 85, height: 700), in: visible) == .left)
    #expect(BarPlacement.orientation(of: CGRect(x: 1625, y: 200, width: 85, height: 700), in: visible) == .right)
}

@Test(arguments: [
    (BarPosition.trailing, CGRect(x: 1404, y: 0, width: 240, height: 85)),
    (BarPosition.leading, CGRect(x: 66, y: 0, width: 240, height: 85)),
    (BarPosition.outside, CGRect(x: 735, y: 93, width: 240, height: 85))
])
func bottomDockPositions(position: BarPosition, expected: CGRect) {
    #expect(BarPlacement.barFrame(dock: bottomDock, bounds: visible, position: position, gap: 8, length: 240) == expected)
}

@Test func ridesTheAutoHideSlide() {
    let sliding = bottomDock.offsetBy(dx: 0, dy: -40)
    #expect(BarPlacement.barFrame(dock: sliding, bounds: visible, position: .trailing, gap: 8, length: 240).minY == -40)
}

@Test func wideDockFallsBackToAbove() {
    let wideDock = CGRect(x: 100, y: 0, width: 1500, height: 85)
    #expect(BarPlacement.barFrame(dock: wideDock, bounds: visible, position: .trailing, gap: 8, length: 240)
            == CGRect(x: 730, y: 93, width: 240, height: 85))
}

@Test func sideDocks() {
    let left = CGRect(x: 0, y: 300, width: 85, height: 400)
    let right = CGRect(x: 1625, y: 300, width: 85, height: 400)
    #expect(BarPlacement.barFrame(dock: left, bounds: visible, position: .outside, gap: 8, length: 240)
            == CGRect(x: 93, y: 380, width: 85, height: 240))
    #expect(BarPlacement.barFrame(dock: right, bounds: visible, position: .outside, gap: 8, length: 240)
            == CGRect(x: 1532, y: 380, width: 85, height: 240))
    #expect(BarPlacement.barFrame(dock: left, bounds: visible, position: .leading, gap: 8, length: 240)
            == CGRect(x: 0, y: 708, width: 85, height: 240))
    #expect(BarPlacement.barFrame(dock: left, bounds: visible, position: .trailing, gap: 8, length: 240)
            == CGRect(x: 0, y: 52, width: 85, height: 240))
}

@Test func thickerBarStaysFlushWithTheScreenEdge() {
    #expect(BarPlacement.barFrame(dock: bottomDock, bounds: visible, position: .trailing, gap: 8, length: 240, thickness: 120)
            .minY == bottomDock.minY)
    let right = CGRect(x: 1625, y: 300, width: 85, height: 400)
    #expect(BarPlacement.barFrame(dock: right, bounds: visible, position: .leading, gap: 8, length: 240, thickness: 120)
            == CGRect(x: 1590, y: 708, width: 120, height: 240))
    #expect(BarPlacement.barFrame(dock: right, bounds: visible, position: .outside, gap: 8, length: 240, thickness: 120)
            == CGRect(x: 1497, y: 380, width: 120, height: 240))
}

@Test func tallSideDockFallsBackToBeside() {
    // Real macOS 26 left Dock: AX (10, 82, 78×977) → only 48 pt free below it.
    let tall = CGRect(x: 10, y: 48, width: 78, height: 977)
    #expect(BarPlacement.barFrame(dock: tall, bounds: visible, position: .trailing, gap: 8, length: 240)
            == CGRect(x: 96, y: 416.5, width: 78, height: 240))
}

/// Recorded on a MacBook (1710 × 1107, macOS 26) with auto-hide on: the floating Dock rests 10 pt above the bottom
/// edge, so the first frames of its hide slide are still entirely on screen.
private enum Recorded {
    static let bounds = CGRect(x: 0, y: 0, width: 1710, height: 1073)
    static let rest = CGRect(x: 312, y: 10, width: 1086, height: 85)
    static let magnified = CGRect(x: 348, y: 10, width: 1014, height: 85)
    static let hiding = [CGRect(x: 314, y: 5, width: 1082, height: 85), CGRect(x: 314, y: 2, width: 1082, height: 85),
                         CGRect(x: 315, y: -1, width: 1080, height: 85), CGRect(x: 318, y: -9, width: 1074, height: 85)]
    static let revealing = [CGRect(x: 326, y: -26, width: 1058, height: 85), CGRect(x: 313, y: 6, width: 1084, height: 85)]
}

@Test func dockStartingToHideIsNotAtRestEvenOnScreen() {
    var rest = DockRest.updated(nil, dock: Recorded.rest, bounds: Recorded.bounds)
    for frame in Recorded.hiding {
        rest = DockRest.updated(rest, dock: frame, bounds: Recorded.bounds)
        #expect(!rest.isAtRest(frame))
        #expect(rest.frame == Recorded.rest)
    }
    #expect(rest.isAtRest(Recorded.magnified))   // magnification changes the width, not the height off the edge
}

@Test func revealingFromHiddenLearnsTheRestOnTheWayUp() {
    var rest: DockRest?
    for frame in Recorded.revealing + [Recorded.rest] { rest = DockRest.updated(rest, dock: frame, bounds: Recorded.bounds) }
    #expect(rest?.frame == Recorded.rest)
}

@Test func heldBarIsPlacedFromTheRestSoItNeitherDipsNorDrifts() {
    // While held the bar is placed from rest.frame; the Dock narrowing as it hides must not move a trailing bar sideways.
    let rest = DockRest.updated(nil, dock: Recorded.rest, bounds: Recorded.bounds)
    for position in [BarPosition.leading, .trailing, .outside] {
        let bar = { (dock: CGRect) in
            BarPlacement.barFrame(dock: dock, bounds: Recorded.bounds, position: position, gap: 8, length: 300)
        }
        for frame in Recorded.hiding {
            #expect(bar(DockRest.updated(rest, dock: frame, bounds: Recorded.bounds).frame) == bar(Recorded.rest))
        }
    }
}

@Test func sideDockRestAndAnotherScreenStartOver() {
    let left = CGRect(x: 4, y: 200, width: 70, height: 600)
    var rest = DockRest.updated(nil, dock: left, bounds: Recorded.bounds)
    #expect(!rest.isAtRest(left.offsetBy(dx: -10, dy: 0)))
    let right = CGRect(x: 1630, y: 200, width: 70, height: 600)
    rest = DockRest.updated(rest, dock: right, bounds: Recorded.bounds)
    #expect(rest.orientation == .right && rest.frame == right)
    #expect(!rest.isAtRest(right.offsetBy(dx: 10, dy: 0)))
    let external = CGRect(x: 1710, y: 0, width: 1920, height: 1050)
    let elsewhere = DockRest.updated(rest, dock: right.offsetBy(dx: 1900, dy: -50), bounds: external)
    #expect(elsewhere.bounds == external)
}

@Test func holdZoneCoversTheGapBetweenDockAndBar() {
    let bar = CGRect(x: 600, y: 93, width: 500, height: 85)   // 8 pt above the Dock
    let zone = BarPlacement.holdZone(bar: bar, dock: bottomDock, orientation: .bottom, screen: screen)
    #expect(zone.contains(CGPoint(x: 800, y: 89)))      // in the gap
    #expect(zone.contains(CGPoint(x: 700, y: 150)))     // on the bar
    #expect(!zone.contains(CGPoint(x: 800, y: 300)))    // well above both
}

@Test func holdZoneReachesTheEdgeUnderAFloatingDock() {
    let bar = CGRect(x: 575, y: 103, width: 559, height: 85)
    let zone = BarPlacement.holdZone(bar: bar, dock: Recorded.rest, orientation: .bottom, screen: screen)
    #expect(zone.contains(CGPoint(x: 800, y: 2)))       // between the floating Dock and the screen edge
    let side = BarPlacement.holdZone(bar: CGRect(x: 1550, y: 300, width: 70, height: 300),
                                     dock: CGRect(x: 1630, y: 200, width: 70, height: 600), orientation: .right, screen: screen)
    #expect(side.contains(CGPoint(x: 1705, y: 400)) && !side.contains(CGPoint(x: 1705, y: 850)))
}
