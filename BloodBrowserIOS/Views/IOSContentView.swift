import SwiftUI
import UIKit

struct IOSContentView: View {
    @EnvironmentObject var store: IOSBrowserStore
    @State private var dragOffset: CGFloat = 0
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        ZStack(alignment: .bottom) {
            // 主内容层（edge-to-edge）
            if let tab = store.activeTab {
                if tab.isStartPage {
                    StartPageView()
                } else {
                    IOSWebView(
                        tab: tab,
                        adBlockEnabled: store.adBlockEnabled,
                        engineMode: store.engineMode,
                        remoteEndpoint: store.remoteBloodEndpoint,
                        injection: store.injectionPayload(for: tab.urlString),
                        onUpdate: { title, url, canBack, canFwd, loading, progress in
                            store.updateActiveMetadata(
                                title: title,
                                url: url,
                                canBack: canBack,
                                canForward: canFwd,
                                isLoading: loading,
                                progress: progress
                            )
                        },
                        onScrollDirection: { dir in
                            // 网页向下滚动时自动收起展开的导航栏为右下角气泡，减少遮挡
                            if dir == .down && store.dockState == .expanded {
                                store.setDockState(.bubble)
                            } else if dir == .up && store.dockState == .hidden {
                                store.setDockState(.bubble)
                            }
                        }
                    )
                    .ignoresSafeArea(edges: .bottom)
                }
            }

            // 顶部极细加载进度条
            if let tab = store.activeTab, !tab.isStartPage, tab.isLoading {
                VStack {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(Color.accentColor)
                            .frame(width: max(12, geo.size.width * tab.progress), height: 2.2)
                            .animation(.easeOut(duration: 0.18), value: tab.progress)
                    }
                    .frame(height: 2.2)
                    Spacer()
                }
            }

            // 顶部轻提示 Toast
            if let toast = store.toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .liquidGlass(in: Capsule())
                        .padding(.top, 14)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 当导航栏被完全隐藏时：底部透明上滑唤回感应区（完全不遮挡网页按钮，只需在屏幕最底部轻扫上滑）
            if store.dockState == .hidden && store.activeTab?.isStartPage != true {
                Color.clear
                    .frame(height: 36)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 16)
                            .onEnded { value in
                                if value.translation.height < -24 {
                                    haptic.impactOccurred()
                                    store.setDockState(.bubble)
                                }
                            }
                    )
                    .ignoresSafeArea(edges: .bottom)
            }

            // 底部控制层（Liquid Glass）
            VStack(spacing: 10) {
                if store.showFindBar {
                    FindOnPageBar()
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if store.activeTab?.isStartPage == true || store.dockState == .expanded {
                    ExpandedGlassDock(dragOffset: $dragOffset)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if store.dockState == .bubble {
                    HStack {
                        Spacer()
                        MinimalCornerBubble()
                    }
                    .padding(.trailing, 16)
                    .padding(.bottom, 14)
                    .transition(.scale(scale: 0.72, anchor: .bottomTrailing).combined(with: .opacity))
                }
            }
        }
        .sheet(isPresented: $store.showAddressSheet) {
            AddressInputSheet()
                .environmentObject(store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showTabSwitcher) {
            TabSwitcherSheet()
                .environmentObject(store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showBookmarks) {
            BookmarksSheet()
                .environmentObject(store)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showHistory) {
            HistorySheet()
                .environmentObject(store)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showExtensions) {
            ExtensionsSheet()
                .environmentObject(store)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showPasswords) { PasswordsSheet().environmentObject(store) }
        .sheet(isPresented: $store.showSettings) {
            SettingsSheet()
                .environmentObject(store)
                .presentationDragIndicator(.visible)
        }
    }
}

// MARK: - 右下角极简 Liquid Glass 悬浮气泡（简洁、与图标同源、带极细加载环）
struct MinimalCornerBubble: View {
    @EnvironmentObject var store: IOSBrowserStore
    @State private var bubbleDragY: CGFloat = 0
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        ZStack {
            // 加载时沿气泡边缘走一圈极细进度环
            if let tab = store.activeTab, tab.isLoading {
                Circle()
                    .trim(from: 0, to: max(0.08, tab.progress))
                    .stroke(Color(red: 0.88, green: 0.31, blue: 0.24), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 48, height: 48)
                    .animation(.easeOut(duration: 0.18), value: tab.progress)
            }

            // 极简同源几何标记（微缩版 App 图标图形）
            ZStack {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .stroke(Color.primary.opacity(0.85), lineWidth: 1.7)
                    .frame(width: 15, height: 15)
                    .offset(x: -2.2, y: -1.4)
                Circle()
                    .stroke(Color.primary.opacity(0.85), lineWidth: 1.6)
                    .frame(width: 11, height: 11)
                    .offset(x: 3.4, y: 2.8)
                Circle()
                    .fill(Color(red: 0.88, green: 0.31, blue: 0.24))
                    .frame(width: 3.5, height: 3.5)
                    .offset(x: -6.2, y: -5.4)
            }
            .frame(width: 46, height: 46)
        }
        .liquidGlass(in: Circle(), interactive: true)
        .offset(y: max(0, bubbleDragY * 0.45))
        .onTapGesture {
            haptic.impactOccurred()
            store.setDockState(.expanded)
        }
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    if value.translation.height > 0 {
                        bubbleDragY = value.translation.height
                    }
                }
                .onEnded { value in
                    let dy = value.translation.height
                    let dx = value.translation.width
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        bubbleDragY = 0
                    }
                    if dy > 32 && abs(dy) > abs(dx) {
                        // 向下滑：暂时完全隐藏气泡
                        haptic.impactOccurred()
                        store.setDockState(.hidden)
                    } else if dx < -40 {
                        // 左滑：下一个标签页
                        store.stepTab(by: 1)
                    } else if dx > 40 {
                        // 右滑：上一个标签页
                        store.stepTab(by: -1)
                    } else if dy < -28 {
                        // 上滑：直接展开导航栏
                        haptic.impactOccurred()
                        store.setDockState(.expanded)
                    }
                }
        )
        .contextMenu {
            if let tab = store.activeTab, !tab.isStartPage {
                Button { store.triggerAction("back") } label: { Label("后退", systemImage: "chevron.left") }
                    .disabled(!tab.canGoBack)
                Button { store.triggerAction("forward") } label: { Label("前进", systemImage: "chevron.right") }
                    .disabled(!tab.canGoForward)
                Button { store.goHome() } label: { Label("回到主页", systemImage: "house") }
                Button { store.toggleBookmarkCurrent() } label: {
                    Label(store.isCurrentBookmarked ? "取消收藏" : "加入收藏", systemImage: store.isCurrentBookmarked ? "star.slash" : "star")
                }
                Divider()
            }
            Button { store.showTabSwitcher = true } label: { Label("标签页 (\(store.tabs.count))", systemImage: "square.on.square") }
            Button { store.showBookmarks = true } label: { Label("收藏夹", systemImage: "book") }
            Button { store.showHistory = true } label: { Label("历史记录", systemImage: "clock") }
            Button { store.setDockState(.hidden) } label: { Label("暂时隐藏", systemImage: "eye.slash") }
        }
    }
}

// MARK: - 展开态 Liquid Glass 导航栏（含 后退 / 前进 / 主页 / 地址栏 / 标签 / 收起）
struct ExpandedGlassDock: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Binding var dragOffset: CGFloat
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    private var isStartPage: Bool {
        store.activeTab?.isStartPage == true
    }

    var body: some View {
        AdaptiveGlassContainer(spacing: 8) {
            VStack(spacing: 8) {
                // 网页内快捷控制行：后退、前进、主页、收藏、标签、收起为气泡
                if !isStartPage, let tab = store.activeTab {
                    HStack(spacing: 0) {
                        Button {
                            haptic.impactOccurred()
                            store.triggerAction("back")
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .disabled(!tab.canGoBack)
                        .opacity(tab.canGoBack ? 1.0 : 0.30)

                        Button {
                            haptic.impactOccurred()
                            store.triggerAction("forward")
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 16, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .disabled(!tab.canGoForward)
                        .opacity(tab.canGoForward ? 1.0 : 0.30)

                        Button {
                            store.goHome()
                        } label: {
                            Image(systemName: "house")
                                .font(.system(size: 15, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }

                        Button {
                            store.toggleBookmarkCurrent()
                        } label: {
                            Image(systemName: store.isCurrentBookmarked ? "star.fill" : "star")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(store.isCurrentBookmarked ? .orange : .primary)
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }

                        Button {
                            haptic.impactOccurred()
                            store.setDockState(.bubble)
                        } label: {
                            Image(systemName: "chevron.down.circle")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 6)
                    .liquidGlass(in: Capsule(), interactive: true)
                }

                // 地址栏 + 标签按钮
                HStack(spacing: 8) {
                    HStack(spacing: 9) {
                        if store.activeTab?.isPrivate == true {
                            Image(systemName: "eye.slash.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.purple)
                        } else if isStartPage {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(.secondary)
                        } else {
                            Image(systemName: store.engineMode == .remoteBlood ? "bolt.fill" : (store.activeTab?.isSecure == true ? "lock.fill" : "globe"))
                                .font(.system(size: 11.5))
                                .foregroundColor(store.engineMode == .remoteBlood ? Color(red: 0.88, green: 0.31, blue: 0.24) : .secondary)
                        }

                        Text(store.activeTab?.displayHost ?? "搜索或输入网址")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundColor(isStartPage ? .secondary : .primary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if !isStartPage, let tab = store.activeTab {
                            Button {
                                store.triggerAction("reload")
                            } label: {
                                Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .liquidGlass(in: Capsule(), interactive: true)
                    .offset(x: dragOffset * 0.22)
                    .onTapGesture {
                        store.addressInput = isStartPage ? "" : (store.activeTab?.urlString ?? "")
                        store.showAddressSheet = true
                    }
                    .gesture(
                        DragGesture(minimumDistance: 14)
                            .onChanged { value in
                                dragOffset = value.translation.width
                            }
                            .onEnded { value in
                                let dx = value.translation.width
                                let dy = value.translation.height
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    dragOffset = 0
                                }
                                if dy > 36 && !isStartPage {
                                    // 下滑：收起到右下角气泡
                                    haptic.impactOccurred()
                                    store.setDockState(.bubble)
                                } else if dy < -46 && abs(dy) > abs(dx) {
                                    store.showTabSwitcher = true
                                } else if dx < -50 {
                                    store.stepTab(by: 1)
                                } else if dx > 50 {
                                    store.stepTab(by: -1)
                                }
                            }
                    )
                    .contextMenu {
                        if !isStartPage, let tab = store.activeTab {
                            Button { store.goHome() } label: { Label("回到主页", systemImage: "house") }
                            Button { store.toggleReaderMode() } label: {
                                Label(tab.isReaderMode ? "退出阅读模式" : "阅读模式", systemImage: "doc.text")
                            }
                            Button { store.showFindBar = true } label: { Label("页内查找", systemImage: "magnifyingglass") }
                            Button { store.toggleDesktopMode() } label: {
                                Label(tab.isDesktopMode ? "切换为移动版" : "请求桌面网站", systemImage: "desktopcomputer")
                            }
                            Button { store.copyCurrentURL() } label: { Label("复制链接", systemImage: "link") }
                            Button { store.openInSafari() } label: { Label("在 Safari 中打开", systemImage: "safari") }
                            Divider()
                        }
                        Button { store.showBookmarks = true } label: { Label("收藏夹", systemImage: "book") }
                        Button { store.showHistory = true } label: { Label("历史记录", systemImage: "clock") }
                        Button { store.showExtensions = true } label: { Label("插件与脚本", systemImage: "puzzlepiece.extension") }
                        Button { store.showSettings = true } label: { Label("设置", systemImage: "gearshape") }
                    }

                    Button {
                        store.showTabSwitcher = true
                    } label: {
                        Text("\(store.tabs.count)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .frame(width: 22, height: 22)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                    .stroke(Color.primary.opacity(0.65), lineWidth: 1.5)
                            )
                            .frame(width: 48, height: 48)
                    }
                    .buttonStyle(.plain)
                    .liquidGlass(in: Circle(), interactive: true)
                }
            }
        }
    }
}

// MARK: - 极简起始页
struct StartPageView: View {
    @EnvironmentObject var store: IOSBrowserStore

    private var startBookmarks: [BookmarkItem] {
        store.bookmarks.filter(\.showOnStartPage)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Spacer(minLength: 48)

                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.82), lineWidth: 2.2)
                        .frame(width: 44, height: 44)
                        .offset(x: -7, y: -4)
                    Circle()
                        .stroke(Color.primary.opacity(0.82), lineWidth: 2.2)
                        .frame(width: 34, height: 34)
                        .offset(x: 9, y: 8)
                    Circle()
                        .fill(Color(red: 0.88, green: 0.31, blue: 0.24))
                        .frame(width: 6, height: 6)
                        .offset(x: -18, y: -16)
                }
                .frame(height: 60)

                if !startBookmarks.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("收藏")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("管理") { store.showBookmarks = true }
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 14)], spacing: 16) {
                            ForEach(startBookmarks) { item in
                                Button {
                                    store.navigateActive(rawInput: item.url)
                                } label: {
                                    VStack(spacing: 7) {
                                        Text(item.initial)
                                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                                            .foregroundColor(.primary)
                                            .frame(width: 56, height: 56)
                                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                        Text(item.title)
                                            .font(.system(size: 11.5))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 26)
                }

                Spacer(minLength: 120)
            }
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}

// MARK: - 页内查找悬浮条
struct FindOnPageBar: View {
    @EnvironmentObject var store: IOSBrowserStore
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            TextField("页内查找…", text: $store.findText)
                .font(.system(size: 14))
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { store.runFind(forward: true) }

            Button { store.runFind(forward: false) } label: {
                Image(systemName: "chevron.up").font(.system(size: 13, weight: .medium))
            }
            Button { store.runFind(forward: true) } label: {
                Image(systemName: "chevron.down").font(.system(size: 13, weight: .medium))
            }
            Button { store.closeFindBar() } label: {
                Image(systemName: "xmark").font(.system(size: 13, weight: .semibold))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(in: Capsule())
        .onAppear { focused = true }
    }
}
