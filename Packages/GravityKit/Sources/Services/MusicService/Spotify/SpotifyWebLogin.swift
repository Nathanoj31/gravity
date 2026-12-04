import AuthenticationServices
import Foundation
import UIKit

/// Einmalige Anmeldung bei Spotify im System-Browserfenster (ASWebAuthenticationSession).
/// Danach erneuert Gravity die Tokens selbst; dieses Fenster erscheint erst wieder,
/// wenn Spotify die Anmeldung zurückzieht oder du dich in Gravity abmeldest.
@MainActor
final class SpotifyWebLogin: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    /// Öffnet `url` und liefert die Rücksprung-URL mit dem Code.
    func authorize(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(callbackScheme)) { callbackURL, error in
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else {
                    continuation.resume(throwing: error ?? SpotifyAuthError.denied)
                }
            }
            session.presentationContextProvider = self
            // Bestehende Spotify-Anmeldung im Browser mitnutzen, damit meist ein Tipp auf „Zustimmen“ reicht.
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            if !session.start() {
                self.session = nil
                continuation.resume(throwing: SpotifyAuthError.denied)
            }
        }
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let windows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
            return windows.first(where: \.isKeyWindow) ?? windows.first ?? ASPresentationAnchor()
        }
    }
}
