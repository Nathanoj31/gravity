import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Letzte Seite: das Jahr auf einer Karte, zum Teilen als Bild.
struct WrappedSummaryPage: View {
    let context: WrappedContext
    let onReplay: () -> Void
    let onClose: () -> Void
    @State private var shareImage: Image?

    var body: some View {
        VStack(spacing: GravitySpacing.medium) {
            WrappedShareCard(review: context.review)
                .aspectRatio(9 / 14, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 16)
                .scaleEffect(context.isActive ? 1 : 0.85)
                .opacity(context.isActive ? 1 : 0)
                .animation(.spring(duration: 0.8, bounce: 0.3), value: context.isActive)
                .frame(maxHeight: .infinity)
            HStack(spacing: GravitySpacing.small) {
                if let shareImage {
                    ShareLink(
                        item: shareImage,
                        preview: SharePreview("Gravity Wrapped \(String(context.review.year))", image: shareImage)
                    ) {
                        capsule("Teilen", systemImage: "square.and.arrow.up", filled: true)
                    }
                }
                Button(action: onReplay) {
                    capsule("Nochmal", systemImage: "arrow.counterclockwise", filled: false)
                }
                Button(action: onClose) {
                    capsule("Fertig", systemImage: "checkmark", filled: false)
                }
            }
            .buttonStyle(.plain)
            .wrappedReveal(context.isActive, delay: 0.5)
        }
        .task(id: context.review) { renderShareImage() }
    }

    private func capsule(_ title: String, systemImage: String, filled: Bool) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .padding(.horizontal, GravitySpacing.medium)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(filled ? Color.black : Color.white)
            .background(filled ? Color.white : Color.white.opacity(0.14), in: .capsule)
            .contentShape(.capsule)
    }

    /// Rendert die Karte einmal als Bild in Story-Format (1080 × 1680 px).
    private func renderShareImage() {
        let renderer = ImageRenderer(content: WrappedShareCard(review: context.review).frame(width: 360, height: 560))
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareImage = Image(uiImage: image)
        }
    }
}

/// Die Teilen-Karte: Kennzahlen des Jahres als Raster auf Akzentrot.
struct WrappedShareCard: View {
    let review: YearInReview

    var body: some View {
        let persona = WrappedText.persona(review)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                GravityLogo(color: .white).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text("GRAVITY WRAPPED").font(.system(size: 12, weight: .heavy).width(.expanded)).opacity(0.85)
                    Text(String(review.year)).font(.system(size: 28, weight: .black).width(.condensed))
                }
                Spacer()
                Text(persona.emoji).font(.system(size: 34))
            }
            Text(persona.title)
                .font(.system(size: 34, weight: .black).width(.condensed))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            grid
            if !review.topExercises.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TOP-ÜBUNGEN").font(.system(size: 11, weight: .heavy).width(.expanded)).opacity(0.75)
                    ForEach(Array(review.topExercises.prefix(3).enumerated()), id: \.offset) { index, exercise in
                        Text("\(index + 1)  \(exercise.name)")
                            .font(.system(size: 16, weight: .bold))
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(22)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                LinearGradient(colors: [Color(hex: 0xFF3030), Color(hex: 0x8E1238)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(Color(hex: 0xFF8A3D).opacity(0.5))
                    .frame(width: 260)
                    .blur(radius: 50)
                    .offset(x: 120, y: -160)
            }
        }
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                stat(GravityFormat.number(Double(review.workouts), maxFractionDigits: 0), "Trainings")
                stat(GravityFormat.number(review.hours, maxFractionDigits: 0), "Stunden")
            }
            GridRow {
                stat(GravityFormat.number(review.volume / 1_000, maxFractionDigits: 1), "Tonnen bewegt")
                stat("\(review.personalRecords)", "Bestleistungen")
            }
            GridRow {
                stat("\(review.longestStreakWeeks)", "Wochen Serie")
                stat(review.topMuscles.first?.muscle.displayName ?? "–", "Top-Muskel")
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(size: 26, weight: .black).width(.condensed))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
