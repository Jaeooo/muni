import SwiftUI

@main
struct MuniApp: App {
    @State private var shelf = Shelf()

    var body: some Scene {
        WindowGroup {
            ShelfView(shelf: shelf)
        }
    }
}
