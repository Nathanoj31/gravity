import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Letzte Seite: die Woche auf einer Karte, zum Teilen als Bild.
struct WeekSummaryPage: View {
    let context: WeekStoryContext
    let onReplay: () -> Void
    let onClose: () -> Void
    @State private var shareImage: Image?

    var body: some View {
        VStack(spacing: GravitySpacing.medium) {
            WeekShareCard(review: context.review)
                .aspectRatio(9 / 14, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 16)
                .scaleEffect(context.isActive ? 1 : 0.85)
                .opacity(context.isActive ? 1 : 0)
                .animation(.spring(duration: 0.8, bounce: 0.3), value: context.isActive)
                .frame(maxHeight: .infinity)
            Text(WeekStoryText.closing(context.review))
                .font(StoryFont.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .storyReveal(context.isActive, delay: 0.35)
            HStack(spacing: GravitySpacing.small) {
                if let shareImage {
                    ShareLink(
                        item: shareImage,
                        preview: SharePreview("Gravity \(WeekStoryText.weekTitle(context.review))", image: shareImage)
                    ) {
                        StoryCapsuleLabel("Teilen", systemImage: "square.and.arrow.up", isFilled: true)
                    }
                }
                Button(action: onReplay) {
                    StoryCapsuleLabel("Nochmal", systemImage: "arrow.counterclockwise")
                }
                Button(action: onClose) {
                    StoryCapsuleLabel("Fertig", systemImage: "checkmark")
                }
            }
            .buttonStyle(.plain)
            .storyReveal(context.isActive, delay: 0.5)
        }
        .task(id: context.review) {
            shareImage = StoryShareImage.render(WeekShareCard(review: context.review))
        }
    }
}

/// Die Teilen-Karte: Kennzahlen der Woche als Raster.
struct WeekShareCard: View {
    let review: WeekInReview

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                GravityLogo(color: .white).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text("GRAVITY WOCHE").font(.gravity(size: 12, weight: .heavy).width(.expanded)).opacity(0.85)
                    Text(WeekStoryText.weekTitle(review)).font(.gravity(size: 28, weight: .black).width(.condensed))
                }
                Spacer()
                if review.isGoalReached {
                    Image(systemName: "checkmark.seal.fill").font(.gravity(size: 30))
                }
            }
            Text(WeekStoryText.dateRange(review))
                .font(.gravity(size: 34, weight: .black).width(.condensed))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            grid
            if let record = review.records.first {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BESTLEISTUNG").font(.gravity(size: 11, weight: .heavy).width(.expanded)).opacity(0.75)
                    Text(record.exercise)
                        .font(.gravity(size: 16, weight: .bold))
                        .lineLimit(1)
                    Text(WeekStoryText.recordValue(record))
                        .font(.gravity(size: 14, weight: .semibold))
                        .opacity(0.85)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(22)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                LinearGradient(colors: [Color(hex: 0x6A35E8), Color(hex: 0xFF3030)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(Color(hex: 0xFF4FA3).opacity(0.5))
                    .frame(width: 260)
                    .blur(radius: 50)
                    .offset(x: 120, y: -160)
            }
        }
    }

    private var grid: some View {
        let stats = review.stats
        let volume = WeekStoryText.volumeNumber(stats.volume)
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                stat("\(stats.trainingDays)/\(review.weeklyTarget)", "Trainingstage")
                stat(GravityFormat.duration(stats.duration), "Im Gym")
            }
            GridRow {
                stat(GravityFormat.number(volume.value, maxFractionDigits: volume.fractionDigits), "\(volume.unit) bewegt")
                stat("\(stats.personalRecords)", "Bestleistungen")
            }
            GridRow {
                stat(review.topMuscles.first?.muscle.displayName ?? "–", "Muskel der Woche")
                stat("\(review.streakWeeks)", review.streakWeeks == 1 ? "Woche Serie" : "Wochen Serie")
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.gravity(size: 26, weight: .black).width(.condensed))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(.gravity(size: 12, weight: .semibold))
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
