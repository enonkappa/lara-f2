//
//  MainHomeView.swift
//  Better lara-f2
//
//  Figma-inspired one-tap main screen:
//  idle -> tap -> exploit -> system -> RemoteCall -> saved tweaks -> done.
//  Uses native iOS 26 Liquid Glass buttons/cards and lively animations.
//

import SwiftUI
import UIKit
import Combine

struct MainHomeView: View {
    @ObservedObject var mgr: laramgr
    @ObservedObject private var store = TweakProfileStore.shared
    @StateObject private var flow: MainFlowController
    @AppStorage("skipSavedTweaksOnTap") private var skipReapply: Bool = false
    @AppStorage("selectedMethod") private var selectedMethod: method = .hybrid
    @State private var breathe = false
    @State private var showUSBConsole = false
    @State private var showUSBCamera = false
    @State private var usbKrwOnlyBusy = false
    @AppStorage("usbprobeScript") private var usbprobeScript: String = USBScriptConsoleView.defaultScript

    init(mgr: laramgr) {
        self.mgr = mgr
        _flow = StateObject(wrappedValue: MainFlowController(mgr: mgr))
    }

    private var systemInitialized: Bool {
        guard mgr.dsready else { return false }
        let vfsOK = !(selectedMethod == .vfs || selectedMethod == .hybrid) || mgr.vfsready
        let sbxOK = !(selectedMethod == .sbx || selectedMethod == .hybrid) || mgr.sbxready
        return vfsOK && sbxOK
    }

    private var respringSuggested: Bool {
        let text = [flow.lastError ?? "", mgr.rcLastError ?? "", mgr.sbProc?.lastError ?? ""]
            .joined(separator: " ")
            .lowercased()
        return text.contains("respring") || text.contains("unresolved")
            || text.contains("quarantine") || text.contains("broken at")
    }

    private var showTopRespringButton: Bool {
        switch flow.stage {
        case .idle:
            return true
        case .done:
            return !flow.needsRespring
        case .failed:
            return !respringSuggested
        case .running:
            return false
        }
    }

    private var idleSubtitle: String {
        if systemInitialized {
            return skipReapply
                ? L("Tap to connect RemoteCall")
                : L("Tap to connect RemoteCall and re-apply tweaks")
        }
        if mgr.dsready { return L("Tap to continue setup") }
        return skipReapply
            ? L("Tap to start exploit")
            : L("Tap to start exploit and re-apply tweaks")
    }

    private var systemStatusLine: String {
        if systemInitialized {
            if mgr.rcready { return L("System initialized") + " · " + L("RemoteCall ready") }
            return L("System initialized")
        }
        if mgr.dsready { return L("Exploit active") }
        return L("Starting up")
    }

    private var percentInt: Int {
        Int((flow.progress * 100).rounded())
    }

    var body: some View {
        ZStack {
            if flow.stage == .idle {
                idleLayout
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.96)),
                        removal: .opacity.combined(with: .scale(scale: 1.04))
                    ))
            } else {
                activeLayout
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .bottom)),
                        removal: .opacity.combined(with: .scale(scale: 1.04))
                    ))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.55, dampingFraction: 0.86), value: flow.stage)
        .overlay(alignment: .topTrailing) {
            if showTopRespringButton {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    mgr.respring()
                } label: {
                    Label(L("Respring"), systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .padding(.top, 2)
                .padding(.trailing, 16)
            }
        }
        .onAppear {
            if usbprobeScript.contains("probe") && !usbprobeScript.contains("fwopen") {
                usbprobeScript = USBScriptConsoleView.defaultScript
            }
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                breathe = true
            }
            flow.handleForeground(mgr: mgr)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            flow.handleForeground(mgr: mgr)
        }
        .onChange(of: mgr.appInBackground) { inBackground in
            if inBackground {
                flow.handleBackground()
            } else {
                flow.handleForeground(mgr: mgr)
            }
        }
        .onChange(of: mgr.dsready) { ready in
            if ready {
                flow.handleForeground(mgr: mgr)
            }
        }
        .onChange(of: flow.stage) { newStage in
            if newStage != .idle {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
        .sheet(isPresented: $showUSBConsole) {
            USBScriptConsoleView(script: $usbprobeScript)
        }
        .sheet(isPresented: $showUSBCamera) {
            USBCameraView()
        }
    }

    // MARK: - Idle

    private var idleLayout: some View {
        VStack(spacing: 0) {
            credit
                .padding(.top, 6)

            Spacer(minLength: 12)

            Button {
                startFlow()
            } label: {
                VStack(spacing: 14) {
                    Text("Better Lara")
                        .font(.system(size: 60, weight: .black, design: .default))
                        .tracking(-1.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(red: 0.88, green: 0.80, blue: 1.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(red: 0.48, green: 0.20, blue: 0.80).opacity(breathe ? 0.65 : 0.22),
                                radius: breathe ? 30 : 14)
                        .scaleEffect(breathe ? 1.025 : 0.985)
                        .padding(.horizontal, 8)

                    Text(idleSubtitle)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(.white.opacity(0.62))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(TitleTapButtonStyle())
            .accessibilityLabel(Text("Better Lara"))
            .accessibilityHint(Text(idleSubtitle))

            if systemInitialized || mgr.rcready || mgr.dsready {
                statusPill
                    .padding(.top, 6)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

            if let error = flow.lastError, !error.isEmpty {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.44))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 30)
                    .padding(.top, 10)
                    .transition(.opacity)
            }

            Spacer(minLength: 12)

            toggleRow
                .padding(.horizontal, 26)
                .padding(.bottom, 10)

            usbToolsPanel
                .padding(.horizontal, 22)
                .padding(.bottom, 12)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: systemInitialized)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: flow.lastError)
    }

    private func startFlow() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        flow.start(mgr: mgr, store: store, skipReapply: skipReapply)
    }

    // KRW-only setup for USB streaming: runs ONLY mgr.run (ds_run -> krw_init +
    // read-only selftest). Never runs VFS, sbx_escape, SpringBoard RemoteCall or
    // saved-tweak reapply, and disables auto-RemoteCall on foreground.
    private func startUSBOnlySetup() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        usbprobe_note("UI: USB Setup (KRW only) tapped")
        RemoteCallDesiredState.isActive = false
        flow.resetToIdle()
        if mgr.dsready {
            usbprobe_note("UI: USB Setup — KRW already ready")
            mgr.logmsg("[usb] Kernel R/W already active — open USB Console and tap Run")
            return
        }
        if usbKrwOnlyBusy || mgr.dsrunning { return }
        usbKrwOnlyBusy = true
        mgr.logmsg("[usb] Starting KRW-only init (no VFS / sbx / RemoteCall)...")
        mgr.run { ok in
            DispatchQueue.main.async {
                self.usbKrwOnlyBusy = false
                let msg = "UI: USB KRW-only mgr.run completion ok=\(ok ? 1 : 0) dsready=\(self.mgr.dsready ? 1 : 0) status=\(self.mgr.dsstatus)"
                msg.withCString { usbprobe_note($0) }
                if ok || self.mgr.dsready {
                    self.mgr.logmsg("[usb] Kernel R/W ready! Plug in webcam, wait 3s, then open USB Console and tap Run.")
                } else {
                    self.mgr.logmsg("[usb] KRW-only init failed: \(self.mgr.dsstatus)")
                }
            }
        }
    }

    private var usbToolsPanel: some View {
        VStack(spacing: 8) {
            Button {
                startUSBOnlySetup()
            } label: {
                HStack(spacing: 8) {
                    if usbKrwOnlyBusy || mgr.dsrunning {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: mgr.dsready ? "checkmark.circle.fill" : "cable.connector")
                    }
                    Text(mgr.dsready ? "USB Setup: KRW Active" : (usbKrwOnlyBusy ? "Starting USB KRW..." : "USB Setup (KRW only)"))
                        .font(.system(size: 14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .laraGlassButton()
            .disabled(usbKrwOnlyBusy || mgr.dsrunning)

            HStack(spacing: 10) {
                Button {
                    usbprobe_note("UI: open USB Console")
                    showUSBConsole = true
                } label: {
                    Label("USB Console", systemImage: "terminal")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .laraGlassButton()

                Button {
                    usbprobe_note("UI: open USB Camera")
                    showUSBCamera = true
                } label: {
                    Label("USB Camera", systemImage: "video")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .laraGlassButton()
            }
        }
    }

    private var credit: some View {
        Text("with ❤️ by eld3rly")
            .font(.system(size: 11, weight: .medium))
            .tracking(0.4)
            .foregroundStyle(.white.opacity(0.34))
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("with love by eld3rly"))
    }

    private var statusPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(systemInitialized ? LaraTheme.accent : Color.white.opacity(0.55))
                .frame(width: 7, height: 7)
            Text(systemInitialized ? L("System initialized") : L("Exploit active"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.88))
            if systemInitialized {
                Text("·")
                    .foregroundStyle(.white.opacity(0.35))
                Text(mgr.rcready ? L("RemoteCall ready") : L("RemoteCall inactive"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassEffect(
            .regular.tint(LaraTheme.accentPurple.opacity(0.28)),
            in: Capsule()
        )
    }

    private var toggleRow: some View {
        HStack(spacing: 12) {
            Text(L("Don't re-apply tweaks"))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.88))
            Toggle("", isOn: $skipReapply)
                .labelsHidden()
                .tint(LaraTheme.accent)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Running / Done / Failed

    private var activeLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            credit
                .padding(.top, 6)

            Text("Better Lara")
                .font(.system(size: 44, weight: .black, design: .default))
                .tracking(-1.3)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 14, y: 5)
                .padding(.horizontal, 2)

            statusLine

            GlassEffectContainer(spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    logCard
                    bottomAction
                }
            }
            .frame(maxHeight: .infinity)

            usbToolsPanel
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
    }

    private var statusLine: some View {
        HStack(spacing: 7) {
            if flow.isRestoring || mgr.rcrunning {
                ProgressView()
                    .controlSize(.mini)
                    .tint(.white.opacity(0.8))
            } else {
                Circle()
                    .fill(systemInitialized ? LaraTheme.accent : Color.white.opacity(0.55))
                    .frame(width: 7, height: 7)
            }
            Text(systemStatusLine)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.80))
                .lineLimit(1)
            if flow.isRestoring {
                Text("· " + L("Restoring RemoteCall…"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassEffect(.regular.tint(LaraTheme.accentPurple.opacity(0.22)), in: Capsule())
    }

    @ViewBuilder
    private var bottomAction: some View {
        switch flow.stage {
        case .done:
            VStack(spacing: 10) {
                if flow.needsRespring {
                    Button {
                        mgr.respring()
                    } label: {
                        Label(L("Respring"), systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .laraGlassButton()
                }
                Button {
                    flow.deactivate(mgr: mgr)
                } label: {
                    Label(L("Deactivate RemoteCall"), systemImage: "power")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassProminentButton(tint: LaraTheme.danger)
                Button {
                    mgr.logmsg("\n[usbprobe] button tapped")
                    DispatchQueue.global(qos: .userInitiated).async {
                        usbprobe_run()
                    }
                } label: {
                    Label("USB Probe", systemImage: "cable.connector")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassButton()
                Button {
                    showUSBConsole = true
                } label: {
                    Label("USB Console", systemImage: "terminal")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassButton()
                Button {
                    showUSBCamera = true
                } label: {
                    Label("USB Camera", systemImage: "video")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassButton()
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        case .failed:
            VStack(spacing: 10) {
                if respringSuggested {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        mgr.respring()
                    } label: {
                        Label(L("Respring"), systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .laraGlassButton()
                }
                Button {
                    flow.retry(mgr: mgr, store: store, skipReapply: skipReapply)
                } label: {
                    Label(L("Retry"), systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassProminentButton(tint: LaraTheme.danger)
                Button {
                    flow.resetToIdle()
                } label: {
                    Text(L("Close"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .laraGlassButton()
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        case .running, .idle:
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.white.opacity(0.9))
                Text("\(percentInt)%")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: flow.progress))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .glassEffect(.regular, in: Capsule())
            .accessibilityLabel(Text(LF("Working… %d%%", percentInt)))
        }
    }

    private var logCard: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(flow.logs.enumerated()), id: \.offset) { index, line in
                            Text(line)
                                .font(.system(size: 12, weight: .regular, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.84))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .id(index)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 6)
                }
                .onChange(of: flow.logs.count) { _ in
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    switch flow.stage {
                    case .running:
                        ProgressView()
                            .tint(.white.opacity(0.85))
                    case .done:
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(LaraTheme.accent)
                    case .failed:
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                    case .idle:
                        EmptyView()
                    }
                    Text(flow.statusText.isEmpty ? L("Ready") : flow.statusText)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white.opacity(0.94))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if flow.stage == .running {
                        Text("\(percentInt)%")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: flow.progress))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }

                if let summary = flow.resultSummary, !summary.isEmpty {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(flow.needsRespring ? Color.orange : Color.white.opacity(0.58))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .transition(.opacity)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [LaraTheme.progressLight, LaraTheme.progressDark],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, geo.size.width * CGFloat(min(max(flow.progress, 0), 1))))
                            .shadow(color: LaraTheme.progressLight.opacity(0.45), radius: 5)
                    }
                }
                .frame(height: 4)
                .padding(.horizontal, 18)
                .animation(.linear(duration: 0.12), value: flow.progress)
            }
            .padding(.bottom, 16)
        }
        .frame(maxHeight: .infinity)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: flow.statusText)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: flow.resultSummary)
    }
}


private struct TitleTapButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

private struct USBScriptConsoleView: View {
    @Binding var script: String
    @Environment(\.dismiss) private var dismiss
    @State private var running = false

    static let defaultScript = "# USB Console (v26): open alt 3 (1024B), commit UVC maxp=1024, 8-packet ISO test.\n# Tip: 'usbprobe_preview_start' via USB Camera button streams live with contiguous frame scheduling.\nfwopen 3\nfwcommit 1 200000 256 192 1024\nfwtest 8 1024\n"

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Commands run in lara's process; output appears in the Logs view. One command per line, '#' starts a comment.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextEditor(text: $script)
                    .font(.system(.footnote, design: .monospaced))
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.never)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(UIColor.secondarySystemBackground)))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
                HStack {
                    Button("Default Script") {
                        script = Self.defaultScript
                    }
                    Spacer()
                    Button {
                        running = true
                        let s = script
                        DispatchQueue.global(qos: .userInitiated).async {
                            usbprobe_run_script(s)
                            DispatchQueue.main.async {
                                running = false
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if running {
                                ProgressView().controlSize(.small)
                            }
                            Label("Run", systemImage: "play.fill")
                        }
                    }
                    .disabled(running)
                }
            }
            .padding()
            .navigationTitle("USB Console")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

private struct USBCameraView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var frame: UIImage?
    @State private var starting = false
    @State private var status = "Starting…"
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private func startStream(restart: Bool) {
        guard !starting else { return }
        starting = true
        status = "Starting…"
        DispatchQueue.global(qos: .userInitiated).async {
            if restart {
                usbprobe_preview_stop()
            }
            let r = usbprobe_preview_start()
            DispatchQueue.main.async {
                starting = false
                if r != 0 {
                    status = "Start failed (see Logs)"
                } else if frame == nil {
                    status = "Waiting for frames…"
                }
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black)
                    if let frame {
                        Image(uiImage: frame)
                            .resizable()
                            .interpolation(.medium)
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack {
                            Spacer()
                            Text(status)
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.black.opacity(0.6))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .padding(.bottom, 8)
                        }
                    } else {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(spacing: 12) {
                    Button {
                        startStream(restart: true)
                    } label: {
                        Label("Restart", systemImage: "video")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(starting)

                    Button {
                        DispatchQueue.global(qos: .userInitiated).async {
                            usbprobe_save_latest_png()
                        }
                    } label: {
                        Label("Save PNG", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        status = "Stopped"
                        frame = nil
                        DispatchQueue.global(qos: .userInitiated).async {
                            usbprobe_preview_stop()
                        }
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                Text("Auto-starts alt 3 (256×192@50). Save PNG writes Documents/usbprobe_frame.png (view in Files → lara).")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .navigationTitle("USB Camera")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                startStream(restart: false)
            }
            .onReceive(timer) { _ in
                if let img = usbprobe_latest_frame_image() {
                    frame = img
                    status = "Streaming"
                }
            }
            .onDisappear {
                DispatchQueue.global(qos: .userInitiated).async {
                    usbprobe_preview_stop()
                }
            }
        }
    }
}
