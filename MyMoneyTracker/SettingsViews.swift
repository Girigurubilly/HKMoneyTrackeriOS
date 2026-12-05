import SwiftUI
import PhotosUI
import UIKit

struct AppearanceSettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject private var book: Book
    @State private var photoItem: PhotosPickerItem? = nil
    private let navChoices = [
        "sun.max", "wallet.pass", "creditcard", "chart.pie", "doc.text", "ellipsis",
        "heart", "star", "leaf", "flame", "bolt", "airplane", "map", "building.columns",
        "ferry", "suitcase", "chart.bar", "chart.xyaxis.line", "house", "person",
        "gift", "cart", "cup.and.saucer", "gamecontroller", "music.note", "camera",
    ]

    var body: some View {
        let _ = book.localeTick
        let _ = settings.paintTick
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.appearanceHint).font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 16)

                section(Copy.accessMode)
                Text(Copy.accessHint).font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
                HStack(spacing: 8) {
                    ForEach(AccessMode.allCases) { mode in
                        Button {
                            settings.accessMode = mode
                            settings.bumpPaint()
                            book.localeTick &+= 0 // force env refresh path
                            book.objectWillChange.send()
                        } label: {
                            Text(mode.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(settings.accessMode == mode ? Color.white : Ink.foreground)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(settings.accessMode == mode ? Ink.accent : Ink.elevated)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)

                section(Copy.fontSize)
                HStack(spacing: 8) {
                    ForEach(FontSizePreset.allCases) { size in
                        Button {
                            settings.fontSize = size
                            settings.bumpPaint()
                            book.objectWillChange.send()
                        } label: {
                            Text(size.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(settings.fontSize == size ? Color.white : Ink.foreground)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(settings.fontSize == size ? Ink.accent : Ink.elevated)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)

                section(Copy.theme)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(ThemePreset.allCases) { preset in
                        Button {
                            settings.theme = preset
                            settings.bumpPaint()
                            book.objectWillChange.send()
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(preset.colors.background)
                                    .overlay(
                                        HStack(spacing: 4) {
                                            Circle().fill(preset.colors.accent).frame(width: 12, height: 12)
                                            Circle().fill(preset.colors.income).frame(width: 12, height: 12)
                                            Circle().fill(preset.colors.expense).frame(width: 12, height: 12)
                                        }
                                    )
                                    .frame(height: 64)
                                Text(preset.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.foreground)
                            }
                            .padding(10)
                            .background(Ink.elevated)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(settings.theme == preset ? Ink.accent : Color.clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)

                section(Copy.zh ? "桌布" : "Wallpaper")
                Text(Copy.zh ? "用相簿相片做背景，唔會經網頁。" : "Pick a photo from the library. Stored on-device only.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
                HStack(spacing: 8) {
                    ForEach(WallpaperMode.allCases) { mode in
                        Button {
                            if mode != .custom { settings.wallpaperMode = mode; settings.bumpPaint() }
                            else if settings.loadWallpaperImage() != nil {
                                settings.wallpaperMode = .custom
                                settings.bumpPaint()
                            }
                        } label: {
                            Text(mode.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(settings.wallpaperMode == mode ? Color.white : Ink.foreground)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(settings.wallpaperMode == mode ? Ink.accent : Ink.elevated)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(Copy.zh ? "揀相" : "Choose photo", systemImage: "photo")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Ink.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.horizontal, 16)
                .onChange(of: photoItem) { _, item in
                    guard let item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let img = UIImage(data: data) {
                            await MainActor.run {
                                settings.saveWallpaper(img)
                                book.objectWillChange.send()
                            }
                        }
                    }
                }
                if settings.wallpaperMode != .none {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.zh ? "透明度" : "Opacity").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Slider(value: Binding(
                            get: { settings.wallpaperOpacity },
                            set: { settings.wallpaperOpacity = $0; settings.bumpPaint() }
                        ), in: 0.12...0.6, step: 0.02)
                    }
                    .padding(.horizontal, 16)
                }
                if settings.loadWallpaperImage() != nil {
                    Button {
                        settings.clearCustomWallpaper()
                        book.objectWillChange.send()
                    } label: {
                        Text(Copy.zh ? "清除自訂桌布" : "Clear custom wallpaper")
                            .font(.system(size: 14)).foregroundStyle(Ink.expense)
                    }
                    .padding(.horizontal, 20)
                }

                section(Copy.zh ? "導覽圖示" : "Nav icons")
                Text(Copy.zh ? "為每個分頁揀 SF Symbol；重設會跟主題預設。" : "Pick an SF Symbol per tab. Reset follows the theme defaults.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
                ForEach(NavSlot.allCases) { slot in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(slot.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(navChoices, id: \.self) { symbol in
                                    let on = settings.icon(for: slot) == symbol
                                    Button {
                                        settings.setNavIcon(slot, symbol)
                                        book.objectWillChange.send()
                                    } label: {
                                        Image(systemName: symbol)
                                            .font(.system(size: 18))
                                            .foregroundStyle(on ? Color.white : Ink.foreground)
                                            .frame(width: 44, height: 44)
                                            .background(on ? Ink.accent : Ink.elevated)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                Button {
                    settings.resetNavIcons()
                    book.objectWillChange.send()
                } label: {
                    Text(Copy.zh ? "重設導覽圖示" : "Reset nav icons")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Ink.accent)
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20).padding(.top, 8)
    }
}

struct SecuritySettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject private var book: Book

    var body: some View {
        let _ = book.localeTick
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.securityHint).font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
                Card {
                    Toggle(isOn: $settings.appLockEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.appLock).foregroundStyle(Ink.foreground)
                            Text(Copy.zh ? "離開後需 Face ID／密碼" : "Require Face ID / passcode after leaving")
                                .font(.system(size: 12)).foregroundStyle(Ink.muted)
                        }
                    }
                    .tint(Ink.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 64)
                    if settings.appLockEnabled {
                        Hairline()
                        Button { settings.lockNow() } label: {
                            HStack {
                                Image(systemName: "lock.fill")
                                Text(Copy.zh ? "立即鎖定" : "Lock now")
                                Spacer()
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52)
                        }
                        .foregroundStyle(Ink.accent)
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
    }
}

struct LockGateView: View {
    @ObservedObject private var settings = AppSettings.shared
    var body: some View {
        ZStack {
            Ink.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.system(size: 36)).foregroundStyle(Ink.accent)
                Text("MoneyTracker").font(.system(size: 22, weight: .bold))
                Text(Copy.zh ? "已鎖定" : "Locked").foregroundStyle(Ink.muted)
                if !settings.lockError.isEmpty {
                    Text(settings.lockError).font(.system(size: 13)).foregroundStyle(Ink.expense).multilineTextAlignment(.center).padding(.horizontal, 24)
                }
                Button(action: settings.authenticate) {
                    Text(Copy.unlock)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: 220)
                        .frame(height: 48)
                        .background(Ink.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
            }
        }
        .onAppear { settings.authenticate() }
    }
}


struct PreferencesSettingsView: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        let _ = book.localeTick
        let mode = book.budgetTargetMode
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.zh ? "預算目標決定「本月尚可花」計唔計全部開支，定係以固定收支為主。" : "Budget target controls whether left-to-spend uses all spending or leans on regulars.")
                .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
            Text(Copy.targetMode).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            HStack(spacing: 8) {
                modeChip("all", Copy.targetAll, Copy.zh ? "所有已入帳開支" : "All posted expenses", mode == "all")
                modeChip("regular", Copy.targetRegular, Copy.zh ? "固定＋一次性為主" : "Regulars + one-offs first", mode == "regular")
            }
            .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Ink.background)
    }
    private func modeChip(_ id: String, _ title: String, _ hint: String, _ on: Bool) -> some View {
        Button { book.budgetTargetMode = id } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? Color.white : Ink.foreground)
                Text(hint).font(.system(size: 11)).foregroundStyle(on ? Color.white.opacity(0.85) : Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? Ink.accent : Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }
}
