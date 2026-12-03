import SwiftUI

public extension View {
    /// Zeigt eine Fehlermeldung als Hinweis, solange `message` gesetzt ist.
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Das hat nicht geklappt",
            isPresented: Binding {
                message.wrappedValue != nil
            } set: { isPresented in
                if !isPresented { message.wrappedValue = nil }
            }
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
