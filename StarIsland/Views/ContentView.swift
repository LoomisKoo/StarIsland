//
//  ContentView.swift
//  StarIsland
//

import SwiftUI

// MARK: - LaunchpadMode

enum LaunchpadMode {
    case normal
    case frequentlyUsed

    var text: String {
        switch self {
        case .normal:
            "normal"
        case .frequentlyUsed:
            "frequentlyUsed"
        }
    }
}

// MARK: - Window Key Notification Coordinator

@MainActor
final class WindowKeyNotificationCoordinator {
    weak var frequentlyUsedVM: FrequentlyUsedAppsViewModel?
    private(set) var selectedMode: LaunchpadMode = .normal
    private nonisolated(unsafe) var observer: NSObjectProtocol?

    func updateSelectedMode(_ mode: LaunchpadMode) {
        selectedMode = mode
    }

    func setupObserver() {
        removeObserver()
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self,
                      self.selectedMode == .frequentlyUsed else {
                    return
                }
                self.frequentlyUsedVM?.refreshSort()
            }
        }
    }

    func removeObserver() {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
    }

    nonisolated deinit {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

// MARK: - ContentView

struct ContentView: View {
    @State private var vm = LaunchpadViewModel()
    @State private var frequentlyUsedVM = FrequentlyUsedAppsViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMode: LaunchpadMode = .normal
    @State private var notificationCoordinator = WindowKeyNotificationCoordinator()
    @Namespace private var tabHighlightNamespace

    init(onDismiss: (() -> Void)? = nil) {
        vm.onDismiss = onDismiss
    }

    var body: some View {
        ZStack {
            LaunchpadView(showsFloatingLayer: selectedMode == .normal)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .environment(vm)
                .opacity(selectedMode == .normal ? 1 : 0)
                .allowsHitTesting(selectedMode == .normal)

            FrequentlyUsedAppsView(onDismiss: vm.onDismiss)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(vm)
                .environment(frequentlyUsedVM)
                .opacity(selectedMode == .frequentlyUsed ? 1 : 0)
                .allowsHitTesting(selectedMode == .frequentlyUsed)
        }
        .background {
            starrySkyBackground
                .ignoresSafeArea()
        }
        .overlay(alignment: .top) {
            if !vm.hasOpenedFolder {
                TabSelector(selectedMode: $selectedMode, namespace: tabHighlightNamespace)
                    .padding(.top, 60)
            }
        }
        .onAppear {
            if selectedMode == .frequentlyUsed {
                frequentlyUsedVM.refreshSort()
            }
            setupWindowKeyNotification()
            handleModeChange(selectedMode)
        }
        .onDisappear {
            removeWindowKeyNotification()
        }
        .onChange(of: selectedMode) { _, newValue in
            handleModeChange(newValue)
        }
    }
}

// MARK: - Helpers

extension ContentView {
    private func setupMonitors() {
        vm.cleanupMonitors()
        vm.setupKeyboardMonitor()
        vm.setupScrollMonitor()
        vm.setupWindowMonitor()
    }

    @MainActor
    private func setupWindowKeyNotification() {
        notificationCoordinator.frequentlyUsedVM = frequentlyUsedVM
        notificationCoordinator.updateSelectedMode(selectedMode)
        notificationCoordinator.setupObserver()
    }

    @MainActor
    private func removeWindowKeyNotification() {
        notificationCoordinator.removeObserver()
    }

    @ViewBuilder
    private var starrySkyBackground: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: Color(red: 0.05, green: 0.03, blue: 0.12), location: 0.0),
                    .init(color: Color(red: 0.10, green: 0.06, blue: 0.20), location: 0.3),
                    .init(color: Color(red: 0.08, green: 0.12, blue: 0.25), location: 0.6),
                    .init(color: Color(red: 0.04, green: 0.08, blue: 0.18), location: 1.0),
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.15, green: 0.10, blue: 0.30).opacity(0.3),
                    Color.clear,
                ]),
                center: .topLeading,
                startRadius: 0,
                endRadius: 800
            )
        }
        .overlay(Color.black.opacity(0.15))
        .background(.ultraThinMaterial)
    }

    private func handleModeChange(_ newMode: LaunchpadMode) {
        notificationCoordinator.updateSelectedMode(newMode)

        if newMode == .normal {
            DispatchQueue.main.async {
                setupMonitors()
            }
        } else {
            vm.cleanupMonitors()
            frequentlyUsedVM.refreshSort()
            prefetchFrequentlyUsedGrid()
        }
    }

    private func prefetchFrequentlyUsedGrid() {
        guard let screen = NSScreen.main else { return }

        Task { @MainActor in
            let gridManager = GridLocationManager()
            gridManager.initParameter(windowSize: screen.frame.size)
        }
    }
}

#Preview {
    ContentView()
}
