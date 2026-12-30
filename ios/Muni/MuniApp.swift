import SwiftUI

@main
struct MuniApp: App {
    @State private var shelf = Shelf()

    init() {
        // A wrong name would only show another font.
        for name in ["NotoSerifKR-Regular", "NotoSerifKR-SemiBold"] {
            assert(UIFont(name: name, size: 16) != nil, "no font \(name)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ShelfView(shelf: shelf)
        }
    }
}
