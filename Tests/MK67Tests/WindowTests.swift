import SwiftUI
import Testing
@testable import MK67

/// The menubar window can offer less height than the content wants.
/// The keyboard picture must keep its size when that happens.
@MainActor @Test(arguments: Model.Tab.allCases)
func keyboardKeepsItsHeight(tab: Model.Tab) {
    let m = Model(live: false, saved: Model.Saved())
    m.tab = tab
    let c = NSHostingController(rootView: RootView(model: m))
    let squeezed = c.sizeThatFits(in: CGSize(width: 480, height: 1)).height
    let natural = c.sizeThatFits(in: CGSize(width: 480, height: 2000)).height
    #expect(natural > 500 && squeezed == natural, "\(tab) collapsed from \(natural) to \(squeezed)")
}
