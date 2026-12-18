import AppKit
import CoreGraphics
import SwiftUI

private enum DunkSection: String, CaseIterable, Identifiable {
    case detector = "Detektor"
    case macroBuilder = "Makrobyggare"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .detector: "viewfinder"
        case .macroBuilder: "puzzlepiece.extension"
        }
    }
}

private struct DependencySetupView: View {
    let version: String
    let onUninstall: () -> Void
    let onFinish: () -> Void
    @State private var refreshToken = 0
    @State private var requestAllPermissions = false

    private var osSupported: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return version.majorVersion >= 15
    }
    private var screenCaptureAllowed: Bool { CGPreflightScreenCaptureAccess() }
    private var automationAllowed: Bool { CGPreflightPostEventAccess() }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.shield.fill").font(.system(size: 30)).foregroundStyle(.cyan)
                VStack(alignment: .leading, spacing: 3) {
                    Text("DunkAssist Beta · första start").font(.title2.weight(.semibold))
                    Text("Version \(version) · kontrollera macOS-komponenter och behörigheter")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            Divider()
            Text("DunkAssist är native och har inga externa bibliotek att installera. ScreenCaptureKit, Vision, AppKit och Core Graphics tillhandahålls av macOS.")
                .font(.callout)
            VStack(alignment: .leading, spacing: 9) {
                SetupStatusRow(code: "DA-000", title: "Appens beroenden", detail: "Alla nödvändiga Apple-ramverk ingår via macOS.", isOK: true)
                SetupStatusRow(code: "DA-001", title: "macOS 15 eller senare", detail: osSupported ? "Systemversionen stöds." : "Uppdatera macOS till version 15 eller senare.", isOK: osSupported)
                SetupStatusRow(code: "DA-101", title: "Skärminspelning", detail: screenCaptureAllowed ? "Behörigheten är aktiv." : "Öppna Integritet och säkerhet → Skärminspelning, slå på DunkAssist och starta om appen.", isOK: screenCaptureAllowed)
                SetupStatusRow(code: "DA-201", title: "Hjälpmedel och inmatning", detail: automationAllowed ? "Behörigheten är aktiv." : "Öppna Integritet och säkerhet → Hjälpmedel, slå på DunkAssist för mus- och tangentbordsblock.", isOK: automationAllowed)
            }
            Toggle("Begär alla nödvändiga behörigheter nu", isOn: $requestAllPermissions)
            HStack {
                Button("Kontrollera igen") { refreshToken += 1 }
                Button("Öppna Skärminspelning") { openPrivacyPane("Privacy_ScreenCapture") }
                Button("Öppna Hjälpmedel") { openPrivacyPane("Privacy_Accessibility") }
                Spacer()
            }
            if requestAllPermissions {
                Button("Begär markerade behörigheter") {
                    _ = CGRequestScreenCaptureAccess()
                    _ = CGRequestPostEventAccess()
                    refreshToken += 1
                }
                .buttonStyle(.borderedProminent)
            }
            if refreshToken > 0 {
                Text("Kontrollerna har uppdaterats.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            HStack {
                Button("Avinstallera DunkAssist…", action: onUninstall).foregroundStyle(.red)
                Spacer()
                Button("Fortsätt") { onFinish() }.buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(minWidth: 620, minHeight: 510)
    }

    private func openPrivacyPane(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct SetupStatusRow: View {
    let code: String
    let title: String
    let detail: String
    let isOK: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isOK ? Color.green : Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("\(code) · \(title)").font(.callout.weight(.semibold))
                    Spacer()
                    Text(isOK ? "OK" : "ÅTGÄRD KRÄVS").font(.caption2.weight(.bold)).foregroundStyle(isOK ? .green : .orange)
                }
                Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(9).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct DetectorRegion: Identifiable {
    let id: UUID
    var name: String
    var tint: Color
    var sourceID: String
    var settings: DetectorRuleSettings
    var isEnabled = true
    /// Normalized top-left coordinates relative to the current capture image.
    var rect: CGRect

    init(id: UUID = UUID(), name: String, tint: Color, sourceID: String, rect: CGRect, settings: DetectorRuleSettings = DetectorRuleSettings()) {
        self.id = id
        self.name = name
        self.tint = tint
        self.sourceID = sourceID
        self.settings = settings
        self.rect = rect
    }
}

private struct RegionScanOutput {
    let summary: String
    let details: String?
    let matched: Bool
    let lines: [RecognizedLine]
}

private enum DetectorMode: String, CaseIterable, Identifiable {
    case text = "Text"
    case stars = "Stjärnor"
    case gender = "Kön"
    case customColor = "Fri färg"
    case number = "Siffra"
    case ivValues = "IV-värden"

    var id: String { rawValue }
}

private enum CaptureSourceMode: String, CaseIterable, Identifiable {
    case display = "Hela skärmen"
    case applications = "Valda appar"
    var id: String { rawValue }
}

private enum TextMatchKind: String, CaseIterable, Identifiable {
    case contains = "Innehåller"
    case exact = "Exakt text"
    var id: String { rawValue }
}

private enum StarMark: String, CaseIterable, Identifiable, Hashable {
    case hiddenAbility = "HA"
    case shiny = "SH"
    case perfect = "Perf"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .hiddenAbility: Color(red: 0.08, green: 0.84, blue: 0.42)
        case .shiny: Color(red: 0.96, green: 0.16, blue: 0.16)
        case .perfect: Color(red: 1.00, green: 0.83, blue: 0.03)
        }
    }

    var markerColor: MarkerColor {
        switch self {
        case .hiddenAbility: .green
        case .shiny: .red
        case .perfect: .yellow
        }
    }
}

private enum GenderMark: String, CaseIterable, Identifiable, Hashable {
    case male = "Male"
    case female = "Female"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .male: Color(red: 0.22, green: 0.59, blue: 0.98)
        case .female: Color(red: 0.96, green: 0.43, blue: 0.72)
        }
    }

    var markerColor: MarkerColor {
        switch self {
        case .male: .blue
        case .female: .pink
        }
    }
}

private enum IVRuleKind: String, CaseIterable, Identifiable {
    case exact = "Exakt följd"
    case parity = "J/U-mönster"
    case count = "Antal av ett värde"
    var id: String { rawValue }
}

private struct DetectorRuleSettings {
    var mode: DetectorMode = .text
    var textQuery = ""
    var textMatchKind: TextMatchKind = .contains
    var selectedStars = Set(StarMark.allCases)
    var requireAllStars = false
    var selectedGenders = Set(GenderMark.allCases)
    var requireAllGenders = false
    var customColor: Color = .orange
    var colorTolerance = 0.24
    var numberQuery = ""
    var ivRuleKind: IVRuleKind = .exact
    var exactIVInput = "31 31 31 31 31 0"
    var parityPattern = "J J J J J U"
    var ivCountValue = "31"
    var ivMinimumCount = 5
    var ivCountComparison: IVCountComparison = .atLeast
}

struct ContentView: View {
    @State private var section: DunkSection = .detector
    @State private var sidebarCollapsed = false
    @State private var showSetupDiagnostics = false
    @State private var showUninstallDialog = false
    @State private var displays: [LiveCaptureDisplay] = []
    @State private var applications: [LiveCaptureApplication] = []
    @State private var selectedDisplayID: CGDirectDisplayID?
    @State private var selectedBundleIDs: Set<String> = []
    @State private var captureSourceMode: CaptureSourceMode = .display
    @State private var isLiveCapture = false
    @State private var capturedImage: CGImage?
    @State private var appImages: [String: CGImage] = [:]
    @State private var selectedAppBundleID: String?
    @State private var appCaptureEngines: [String: LiveCaptureEngine] = [:]
    @State private var draftRegionRect: CGRect?
    @State private var regions: [DetectorRegion] = []
    @State private var selectedRegionID: UUID?
    @State private var regionResults: [UUID: RegionScanOutput] = [:]
    @State private var regionName = "Ruta A"
    @State private var regionTint: Color = .cyan
    @State private var editingRegionID: UUID?
    @State private var previewZoom: Double = 1
    @State private var previewOffset = CGSize.zero
    @State private var status = "Välj en skärm eller flera appar för att börja."
    @State private var errorMessage: String?
    @State private var permissionNeeded = false
    @State private var isBusy = false
    @State private var liveCaptureEngine = LiveCaptureEngine()
    @StateObject private var macroEditor = MacroEditorStore()
    @State private var coordinatePickingBlockID: UUID?
    @State private var coordinateGlobalMonitor: Any?
    @State private var coordinateLocalMonitor: Any?
    @StateObject private var macroRunner = MacroRunner()

    private let captureService = CaptureService()

    private var setupBuildVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "2"
        return "\(version) (\(build))"
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()

            Group {
                switch section {
                case .detector:
                    detectorPage
                case .macroBuilder:
                    macroBuilderPage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .alert("DunkAssist kunde inte slutföra åtgärden", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "Ett okänt fel inträffade.")
        }
        .confirmationDialog("Avinstallera DunkAssist?", isPresented: $showUninstallDialog, titleVisibility: .visible) {
            Button("Flytta appen till papperskorgen och behåll makron", role: .destructive) { beginUninstall(removeMacroData: false) }
            Button("Ta bort appen och alla sparade makron", role: .destructive) { beginUninstall(removeMacroData: true) }
            Button("Avbryt", role: .cancel) { }
        } message: {
            Text("Avinstalleringen flyttar appen från dess nuvarande plats till papperskorgen. Du väljer om lokala makron och inställningar ska sparas.")
        }
        .sheet(isPresented: $showSetupDiagnostics) {
            DependencySetupView(
                version: setupBuildVersion,
                onUninstall: { showSetupDiagnostics = false; showUninstallDialog = true },
                onFinish: {
                    UserDefaults.standard.set(setupBuildVersion, forKey: "DunkAssist.lastSetupVersion")
                    showSetupDiagnostics = false
                }
            )
        }
        .task {
            await refreshCaptureChoices()
            macroEditor.load()
            macroRunner.installHotkeys()
            if UserDefaults.standard.string(forKey: "DunkAssist.lastSetupVersion") != setupBuildVersion {
                showSetupDiagnostics = true
            }
        }
        .onChange(of: currentSourceID) { _, _ in
            capturedImage = captureSourceMode == .applications
                ? selectedAppBundleID.flatMap { appImages[$0] }
                : nil
            draftRegionRect = nil
            selectedRegionID = visibleRegions.first?.id
            previewOffset = .zero
        }
        .onDisappear {
            Task { await stopLiveCapture() }
            macroRunner.removeHotkeys()
            cancelCoordinatePick()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 8) {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.cyan)
                    .frame(width: 38, height: 38)
                    .background(Color.cyan.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                if !sidebarCollapsed {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("DunkAssist").font(.headline)
                        Text("Avelsassistent för Pokémon").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Menu {
                    Button("Kontrollera installation…") { showSetupDiagnostics = true }
                    Button("Avinstallera DunkAssist…", role: .destructive) { showUninstallDialog = true }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton)
                    .help("Installation och avinstallation")
                Button { withAnimation(.easeInOut(duration: 0.18)) { sidebarCollapsed.toggle() } } label: {
                    Image(systemName: sidebarCollapsed ? "sidebar.right" : "sidebar.left")
                }
                .buttonStyle(.plain).help(sidebarCollapsed ? "Visa huvudmenyn" : "Minimera huvudmenyn")
            }
            .padding(.top, 8)

            VStack(alignment: .leading, spacing: 7) {
                if !sidebarCollapsed {
                    Text("ARBETSYTA")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 10)
                }

                ForEach(DunkSection.allCases) { item in
                    Button {
                        section = item
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.icon)
                                .frame(width: 18)
                            if !sidebarCollapsed { Text(item.rawValue) }
                            Spacer(minLength: 0)
                        }
                        .font(.system(size: 13, weight: section == item ? .semibold : .regular))
                        .foregroundStyle(section == item ? Color.primary : Color.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(section == item ? Color.cyan.opacity(0.12) : .clear,
                                    in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .help(item.rawValue)
                }
            }

            Spacer()

            if !sidebarCollapsed { VStack(alignment: .leading, spacing: 5) {
                Text(section == .detector ? "STEG 3 AV 6" : "STEG 4 AV 6")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Text(section == .detector ? "Detektorsökningar" : "Makrobyggare")
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11)) }
        }
        .padding(16)
        .frame(width: sidebarCollapsed ? 72 : 225)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var detectorPage: some View {
        VStack(spacing: 0) {
            pageHeader(
                title: "Detektor",
                subtitle: "Fånga skärmen live, skapa flera sökrutor och kör en regel i dem."
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if permissionNeeded {
                        permissionCard
                    }

                    targetCard

                    if captureSourceMode == .applications && !appImages.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                ForEach(applications.filter { appImages[$0.bundleIdentifier] != nil }) { app in
                                    VStack(alignment: .leading, spacing: 6) {
                                        Label(app.name, systemImage: "macwindow")
                                            .font(.caption.weight(.semibold))
                                        GeometryReader { preview in
                                            ZStack {
                                                Image(nsImage: NSImage(cgImage: appImages[app.bundleIdentifier]!, size: NSSize(width: appImages[app.bundleIdentifier]!.width, height: appImages[app.bundleIdentifier]!.height)))
                                                    .resizable().scaledToFit()
                                                ForEach(regions.filter { $0.sourceID == "app:\(selectedDisplayID ?? 0):\(app.bundleIdentifier)" }) { region in
                                                    Rectangle()
                                                        .stroke(region.tint, lineWidth: 2)
                                                        .frame(width: preview.size.width * region.rect.width, height: preview.size.height * region.rect.height)
                                                        .position(x: preview.size.width * (region.rect.minX + region.rect.width / 2), y: preview.size.height * (region.rect.minY + region.rect.height / 2))
                                                }
                                            }
                                            .frame(width: 330, height: 210)
                                            .background(.black)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .onTapGesture {
                                                selectedAppBundleID = app.bundleIdentifier
                                                capturedImage = appImages[app.bundleIdentifier]
                                                selectedRegionID = regions.first(where: { $0.sourceID == "app:\(selectedDisplayID ?? 0):\(app.bundleIdentifier)" })?.id
                                            }
                                        }
                                        .frame(width: 330, height: 210)
                                    }
                                    .padding(8)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }

                    if let capturedImage {
                        regionCard(image: capturedImage)
                        ForEach(visibleRegions) { region in
                            if region.isEnabled { regionSettingsCard(region) }
                        }
                    } else {
                        introCard
                    }
                }
                .padding(22)
                .frame(maxWidth: 1000, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var macroBuilderPage: some View {
        VStack(spacing: 0) {
            pageHeader(title: "Makrobyggare", subtitle: "Bygg flera Scratch-liknande startskript med nästlade villkor och loopar.")
            MacroBuilderView(
                store: macroEditor,
                runner: macroRunner,
                regionOptions: regions.filter(\.isEnabled).map { region in
                    let parts = region.sourceID.split(separator: ":", maxSplits: 2).map(String.init)
                    let source: String
                    if parts.first == "app", parts.count == 3 {
                        source = applications.first(where: { $0.bundleIdentifier == parts[2] })?.name ?? parts[2]
                    } else if parts.first == "display", parts.count == 2, let id = UInt32(parts[1]) {
                        source = displays.first(where: { $0.displayID == id })?.name ?? "Skärm"
                    } else { source = "Skärm" }
                    return MacroRegionOption(id: region.id, name: region.name, title: "\(region.name) · \(source)")
                },
                onRun: { prepareMacro() },
                onPickCoordinate: { beginCoordinatePick(for: $0) },
                onScan: { scanForMacro(block: $0) }
            )
        }
    }

    private func beginUninstall(removeMacroData: Bool) {
        let helperURL = FileManager.default.temporaryDirectory.appendingPathComponent("dunkassist-uninstall-\(UUID().uuidString).sh")
        let script = """
        #!/bin/sh
        app_path="$1"
        remove_data="$2"
        sleep 2
        /usr/bin/osascript - "$app_path" <<'APPLESCRIPT'
        on run argv
            set targetApp to POSIX file (item 1 of argv) as alias
            tell application "Finder" to delete targetApp
        end run
        APPLESCRIPT
        if [ "$remove_data" = "1" ]; then
            /usr/bin/defaults delete com.dunkassist.mac >/dev/null 2>&1 || true
            /bin/rm -f "$HOME/Library/Preferences/com.dunkassist.mac.plist"
        fi
        /bin/rm -f "$0"
        """
        do {
            try script.write(to: helperURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helperURL.path)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = [helperURL.path, Bundle.main.bundleURL.path, removeMacroData ? "1" : "0"]
            try process.run()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NSApp.terminate(nil) }
        } catch {
            errorMessage = "Avinstalleraren kunde inte starta (DA-401). Starta om DunkAssist och försök igen. \(error.localizedDescription)"
        }
    }

    private func prepareMacro() {
        guard !macroEditor.scripts.isEmpty else { return }
        MacroStartPanel.shared.show(
            onStart: { runMacro() },
            onCancel: { macroEditor.status = "Start avbröts." }
        )
        macroEditor.status = "Bekräfta starten i den flytande panelen."
    }

    private func runMacro() {
        guard !macroEditor.scripts.isEmpty else { return }
        guard CGPreflightPostEventAccess() || CGRequestPostEventAccess() else {
            macroEditor.status = "Ge DunkAssist behörighet för Hjälpmedel innan du kör mus- och tangentblock."
            return
        }
        macroRunner.removeHotkeys()
        macroRunner.installHotkeys()
        macroRunner.arm(macroEditor.scripts, functions: macroEditor.functions) { block in
            self.scanForMacro(block: block)
        }
        macroEditor.status = "Makrot körs eller väntar på en händelse."
    }

    private func beginCoordinatePick(for blockID: UUID) {
        cancelCoordinatePick()
        coordinatePickingBlockID = blockID
        macroEditor.status = "Klicka där musen ska flyttas."
        let receive: (NSEvent) -> Void = { _ in
            let point = NSEvent.mouseLocation
            let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
            guard let screen else { return }
            let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            Task { @MainActor in
                macroEditor.updateBlock(blockID) { block in
                    block.x = min(1, max(0, (point.x - screen.frame.minX) / screen.frame.width))
                    block.y = min(1, max(0, (screen.frame.maxY - point.y) / screen.frame.height))
                    block.values["x"] = String(block.x)
                    block.values["y"] = String(block.y)
                    block.displayID = displayID
                }
                macroEditor.status = "Musposition sparad i blocket."
                cancelCoordinatePick()
            }
        }
        coordinateGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown, handler: receive)
        coordinateLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            receive(event)
            return event
        }
    }

    private func cancelCoordinatePick() {
        if let coordinateGlobalMonitor { NSEvent.removeMonitor(coordinateGlobalMonitor) }
        if let coordinateLocalMonitor { NSEvent.removeMonitor(coordinateLocalMonitor) }
        coordinateGlobalMonitor = nil
        coordinateLocalMonitor = nil
        coordinatePickingBlockID = nil
    }

    @MainActor
    private func scanForMacro(block: MacroBlock) -> Bool {
        let name = block.values["region"].flatMap { $0.isEmpty ? nil : $0 } ?? block.regionName
        let selectedRegionID = UUID(uuidString: block.values["regionID"] ?? "")
        guard let region = regions.first(where: { candidate in
            candidate.isEnabled && (candidate.id == selectedRegionID
                || (selectedRegionID == nil && candidate.name.localizedCaseInsensitiveCompare(name) == .orderedSame))
        }) else { return false }

        let image: CGImage?
        if region.sourceID == currentSourceID {
            image = capturedImage
        } else if region.sourceID.hasPrefix("app:") {
            let parts = region.sourceID.split(separator: ":", maxSplits: 2)
            image = parts.count == 3 ? appImages[String(parts[2])] : nil
        } else {
            image = capturedImage
        }
        guard let image else { return false }

        var settings = region.settings
        switch block.kind {
        case .scanText: settings.mode = .text
        case .scanColor: settings.mode = .customColor
        case .scanGender: settings.mode = .gender
        case .scanStar: settings.mode = .stars
        case .scanNumber: settings.mode = .number
        case .scanCombination: settings.mode = .ivValues
        default: break
        }
        if let query = block.values["query"], !query.isEmpty { settings.textQuery = query }
        do {
            let result = try scanRegion(in: image, region: region.rect, settings: settings)
            regionResults[region.id] = result
            return result.matched
        } catch {
            regionResults[region.id] = RegionScanOutput(summary: error.localizedDescription, details: nil, matched: false, lines: [])
            return false
        }
    }

    private func pageHeader(title: String, subtitle: String) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 25, weight: .bold))
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 7) {
                Circle()
                    .fill(isBusy ? Color.orange : (isLiveCapture ? Color.green : (capturedImage == nil ? Color.gray : Color.secondary)))
                    .frame(width: 8, height: 8)
                Text(isBusy ? "Arbetar" : (isLiveCapture ? "Live" : (capturedImage == nil ? "Redo" : "Pausad")))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.045), in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) { Divider() }
    }

    private var targetCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Skärmkälla", systemImage: "macwindow")
                .font(.headline)

            HStack(spacing: 10) {
                Picker("Fångstläge", selection: $captureSourceMode) {
                    ForEach(CaptureSourceMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
                .disabled(isLiveCapture || isBusy)

                Picker("Skärm", selection: $selectedDisplayID) {
                    Text("Välj skärm").tag(nil as CGDirectDisplayID?)
                    ForEach(displays) { display in
                        Text(display.name).tag(Optional(display.displayID))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .disabled(displays.isEmpty || isLiveCapture || isBusy)

                Button {
                    Task { await refreshCaptureChoices() }
                } label: {
                    Label("Uppdatera", systemImage: "arrow.clockwise")
                }
                .disabled(isBusy || isLiveCapture)

                Button {
                    Task {
                        if isLiveCapture {
                            await stopLiveCapture()
                        } else {
                            await startLiveCapture()
                        }
                    }
                } label: {
                    Label(isLiveCapture ? "Stoppa live" : "Starta live", systemImage: isLiveCapture ? "stop.fill" : "dot.radiowaves.left.and.right")
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedDisplayID == nil || isBusy || (!isLiveCapture && captureSourceMode == .applications && selectedBundleIDs.isEmpty))
            }

            if captureSourceMode == .applications {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Varje vald app får en egen liveförhandsvisning")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    if applications.isEmpty {
                        Text("Inga appar hittades. Öppna Chrome eller Roblox och uppdatera.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .leading)], alignment: .leading, spacing: 6) {
                                ForEach(applications) { application in
                                    Toggle(isOn: Binding(
                                        get: { selectedBundleIDs.contains(application.bundleIdentifier) },
                                        set: { isSelected in
                                            if isSelected {
                                                selectedBundleIDs.insert(application.bundleIdentifier)
                                            } else {
                                                selectedBundleIDs.remove(application.bundleIdentifier)
                                            }
                                        }
                                    )) {
                                        Text(application.name)
                                            .lineLimit(1)
                                    }
                                    .toggleStyle(.checkbox)
                                    .disabled(isLiveCapture || isBusy)
                                }
                            }
                        }
                        .frame(height: min(120, CGFloat(max(1, applications.count / 2 + 1) * 27)))
                    }
                }
                .padding(10)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
            }

            HStack(spacing: 7) {
                Image(systemName: "info.circle")
                Text(status)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.07)))
    }

    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "rectangle.dashed.badge.record")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 5) {
                Text("Tillåt skärminspelning")
                    .font(.headline)
                Text("macOS behöver ge DunkAssist tillgång till skärmfångst. Om du precis slog på behörigheten kan du behöva starta om appen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Öppna Systeminställningar") {
                    openScreenCaptureSettings()
                }
                .padding(.top, 4)
            }
            Spacer()
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                Image(systemName: "scope")
                    .font(.title2)
                    .foregroundStyle(Color.cyan)
                    .frame(width: 46, height: 46)
                    .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Prova en sökruta")
                        .font(.headline)
                    Text("Läs text i en eller flera appar eller på hela skärmen.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
            Text("Starta livefångst och dra ut en eller flera namngivna sökrutor. Bilden uppdateras löpande medan appen är igång.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
    }

    private func regionCard(image: CGImage) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sökrutor")
                        .font(.headline)
                    Text("Dra över bilden och lägg till flera namngivna områden. Den aktiva sökregeln körs i alla rutor.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Rensa markering") {
                    draftRegionRect = nil
                    editingRegionID = nil
                }
                .disabled(draftRegionRect == nil)
            }

            RegionPickerView(
                image: image,
                regions: visibleRegions,
                draftSelection: $draftRegionRect,
                selectedRegionID: selectedRegionID,
                zoom: previewZoom,
                offset: previewOffset,
                onZoom: { delta in previewZoom = min(4, max(1, previewZoom + delta)) },
                onPan: { delta in previewOffset.width += delta.width; previewOffset.height += delta.height },
                draftTint: regionTint,
                draftLabel: regionName.isEmpty ? "Ny sökruta" : regionName
            )
            .frame(height: 385)
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.primary.opacity(0.1)))

            HStack(spacing: 10) {
                Label("Zoom", systemImage: "plus.magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: $previewZoom, in: 1...4, step: 0.25)
                    .frame(maxWidth: 240)
                Text("\(previewZoom, format: .number.precision(.fractionLength(2)))×")
                    .font(.caption.monospacedDigit())
                Spacer()
            }

            HStack(spacing: 10) {
                TextField("Rutans namn", text: $regionName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)

                ColorPicker("Rutans färg", selection: $regionTint, supportsOpacity: false)
                    .frame(width: 150)

                Button {
                    addDraftRegion()
                } label: {
                    Label(editingRegionID == nil ? "Lägg till sökruta" : "Spara ruta", systemImage: editingRegionID == nil ? "plus" : "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(draftRegionRect == nil || currentSourceID == nil)
                Spacer()
            }

            if !visibleRegions.isEmpty {
                VStack(spacing: 6) {
                    ForEach(visibleRegions) { region in
                        HStack(spacing: 10) {
                            Button {
                                selectedRegionID = region.id
                            } label: {
                                HStack(spacing: 9) {
                                    RoundedRectangle(cornerRadius: 3)
                                    .fill(region.tint)
                                        .frame(width: 13, height: 13)
                                    Text(region.name)
                                        .font(.callout.weight(selectedRegionID == region.id ? .semibold : .regular))
                                    Spacer()
                                    if selectedRegionID == region.id {
                                        Text("Vald")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Picker("Söktyp", selection: Binding(
                                get: { region.settings.mode },
                                set: { mode in
                                    if let index = regions.firstIndex(where: { $0.id == region.id }) {
                                        regions[index].settings.mode = mode
                                    }
                                }
                            )) {
                                ForEach(DetectorMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                            }
                            .labelsHidden()
                            .frame(width: 130)

                            Toggle("Aktiv", isOn: Binding(
                                get: { region.isEnabled },
                                set: { enabled in
                                    if let index = regions.firstIndex(where: { $0.id == region.id }) {
                                        regions[index].isEnabled = enabled
                                    }
                                }
                            ))
                            .toggleStyle(.checkbox)
                            .fixedSize()

                            Button {
                                editingRegionID = region.id
                                selectedRegionID = region.id
                                regionName = region.name
                                regionTint = region.tint
                                draftRegionRect = region.rect
                            } label: {
                                Label("Redigera", systemImage: "pencil")
                            }
                            .buttonStyle(.borderless)
                            .help("Måla om rutan och spara ändringen")

                            Button {
                                regions.removeAll { $0.id == region.id }
                                regionResults.removeValue(forKey: region.id)
                                if selectedRegionID == region.id { selectedRegionID = nil }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Ta bort sökrutan")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(selectedRegionID == region.id ? Color.cyan.opacity(0.10) : Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
                        .opacity(region.isEnabled ? 1 : 0.48)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.07)))
    }

    private func regionSettingsCard(_ region: DetectorRegion) -> some View {
        let settings = region.settings
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Sök i \(region.name)", systemImage: "line.3.horizontal.decrease.circle")
                    .font(.headline)
                Spacer()
                Picker("Söktyp", selection: settingBinding(region.id, \.mode, default: .text)) {
                    ForEach(DetectorMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                }
                .labelsHidden().frame(width: 170)
                Button { scanRegion(id: region.id) } label: {
                    Label("Sök", systemImage: "text.viewfinder")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!region.isEnabled || capturedImage == nil || isBusy || !isValid(settings))
            }
            switch settings.mode {
            case .text:
                HStack {
                    TextField("Text att hitta", text: settingBinding(region.id, \.textQuery, default: ""))
                        .textFieldStyle(.roundedBorder)
                    Picker("Matchning", selection: settingBinding(region.id, \.textMatchKind, default: .contains)) {
                        ForEach(TextMatchKind.allCases) { Text($0.rawValue).tag($0) }
                    }.frame(width: 140)
                }
            case .stars:
                HStack {
                    ForEach(StarMark.allCases) { mark in
                        Toggle(mark.rawValue, isOn: Binding(
                            get: { regions.first(where: { $0.id == region.id })?.settings.selectedStars.contains(mark) ?? false },
                            set: { value in if let i = regions.firstIndex(where: { $0.id == region.id }) { if value { regions[i].settings.selectedStars.insert(mark) } else { regions[i].settings.selectedStars.remove(mark) } } }
                        )).toggleStyle(.checkbox)
                    }
                    Toggle("Kräv alla", isOn: settingBinding(region.id, \.requireAllStars, default: false)).toggleStyle(.checkbox)
                }
            case .gender:
                HStack {
                    ForEach(GenderMark.allCases) { mark in
                        Toggle(mark.rawValue, isOn: Binding(
                            get: { regions.first(where: { $0.id == region.id })?.settings.selectedGenders.contains(mark) ?? false },
                            set: { value in if let i = regions.firstIndex(where: { $0.id == region.id }) { if value { regions[i].settings.selectedGenders.insert(mark) } else { regions[i].settings.selectedGenders.remove(mark) } } }
                        )).toggleStyle(.checkbox)
                    }
                    Toggle("Kräv båda", isOn: settingBinding(region.id, \.requireAllGenders, default: false)).toggleStyle(.checkbox)
                }
            case .customColor:
                HStack {
                    ColorPicker("Målfärg", selection: settingBinding(region.id, \.customColor, default: .orange), supportsOpacity: false)
                    Button { pickColorFromScreen(regionID: region.id) } label: {
                        Label("Pipett", systemImage: "eyedropper")
                    }
                    Slider(value: settingBinding(region.id, \.colorTolerance, default: 0.24), in: 0.03...0.8).frame(maxWidth: 200)
                }
            case .number:
                TextField("Tal att hitta", text: settingBinding(region.id, \.numberQuery, default: "")).textFieldStyle(.roundedBorder).frame(maxWidth: 260)
            case .ivValues:
                HStack {
                    Picker("IV-regel", selection: settingBinding(region.id, \.ivRuleKind, default: .exact)) {
                        ForEach(IVRuleKind.allCases) { Text($0.rawValue).tag($0) }
                    }.frame(width: 190)
                    if settings.ivRuleKind == .exact {
                        TextField("Sex tal", text: settingBinding(region.id, \.exactIVInput, default: "31 31 31 31 31 0")).textFieldStyle(.roundedBorder)
                    } else if settings.ivRuleKind == .parity {
                        TextField("J/U-mönster", text: settingBinding(region.id, \.parityPattern, default: "J J J J J U")).textFieldStyle(.roundedBorder)
                    } else {
                        TextField("Värde", text: settingBinding(region.id, \.ivCountValue, default: "31")).textFieldStyle(.roundedBorder).frame(width: 90)
                        Stepper("Minst \(settings.ivMinimumCount) av 6", value: settingBinding(region.id, \.ivMinimumCount, default: 5), in: 0...6)
                    }
                }
            }
            if let output = regionResults[region.id] {
                Label(output.summary, systemImage: output.matched ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(output.matched ? Color.green : Color.orange)
                if let details = output.details { Text(details).font(.caption.monospaced()).foregroundStyle(.secondary) }
                ForEach(output.lines) { Text($0.text).font(.system(.caption, design: .monospaced)) }
            }
        }
        .padding(13)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    private func settingBinding<Value>(_ id: UUID, _ keyPath: WritableKeyPath<DetectorRuleSettings, Value>, default fallback: Value) -> Binding<Value> {
        Binding(
            get: { regions.first(where: { $0.id == id })?.settings[keyPath: keyPath] ?? fallback },
            set: { value in if let i = regions.firstIndex(where: { $0.id == id }) { regions[i].settings[keyPath: keyPath] = value } }
        )
    }

    private func isValid(_ settings: DetectorRuleSettings) -> Bool {
        switch settings.mode {
        case .text, .customColor: true
        case .stars: !settings.selectedStars.isEmpty
        case .gender: !settings.selectedGenders.isEmpty
        case .number: !canonicalInteger(settings.numberQuery).isEmpty
        case .ivValues:
            switch settings.ivRuleKind {
            case .exact: (try? IVSearch.parseSixValues(from: settings.exactIVInput)) != nil
            case .parity: (try? IVSearch.parseParityPattern(settings.parityPattern)) != nil
            case .count: !canonicalInteger(settings.ivCountValue).isEmpty
            }
        }
    }

    private func ruleHint(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func selectionChip(
        label: String,
        color: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(label).font(.system(size: 12, weight: .semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? color.opacity(0.17) : Color.primary.opacity(0.04),
                        in: Capsule())
            .overlay(Capsule().stroke(isSelected ? color.opacity(0.65) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var currentSourceID: String? {
        guard let selectedDisplayID else { return nil }
        switch captureSourceMode {
        case .display:
            return "display:\(selectedDisplayID)"
        case .applications:
            guard let selectedAppBundleID else { return nil }
            return "app:\(selectedDisplayID):\(selectedAppBundleID)"
        }
    }

    private var visibleRegions: [DetectorRegion] {
        guard let currentSourceID else { return [] }
        return regions.filter { $0.sourceID == currentSourceID }
    }

    @MainActor
    private func refreshCaptureChoices() async {
        if !CGPreflightScreenCaptureAccess(), !CGRequestScreenCaptureAccess() {
            permissionNeeded = true
            status = "Ge DunkAssist skärminspelningsbehörighet i Systeminställningar och försök igen."
            return
        }

        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        do {
            let choices = try await LiveCaptureEngine.availableChoices()
            displays = choices.displays
            applications = choices.applications
            if let selectedDisplayID, displays.contains(where: { $0.displayID == selectedDisplayID }) {
                // Keep the selected screen when refreshing the list.
            } else {
                selectedDisplayID = displays.first?.displayID
            }
            let availableIDs = Set(applications.map(\.bundleIdentifier))
            selectedBundleIDs.formIntersection(availableIDs)
            permissionNeeded = false
            status = "\(displays.count) skärm(ar) och \(applications.count) appar tillgängliga."
        } catch {
            permissionNeeded = !CGPreflightScreenCaptureAccess()
            status = "Kunde inte läsa tillgängliga skärmar och appar."
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func startLiveCapture() async {
        guard let selectedDisplayID else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil

        if !CGPreflightScreenCaptureAccess(), !CGRequestScreenCaptureAccess() {
            permissionNeeded = true
            status = "Ge DunkAssist skärminspelningsbehörighet och försök igen."
            return
        }

        do {
            await liveCaptureEngine.stop()
            for engine in appCaptureEngines.values { await engine.stop() }
            appCaptureEngines.removeAll()
            switch captureSourceMode {
            case .display:
                liveCaptureEngine.onFrame = { image in capturedImage = image }
                liveCaptureEngine.onError = { error in
                    isLiveCapture = false
                    status = "Livefångsten stoppades av macOS."
                    errorMessage = error.localizedDescription
                }
                try await liveCaptureEngine.start(displayID: selectedDisplayID, selection: .display, framesPerSecond: 3)
            case .applications:
                await liveCaptureEngine.stop()
                for engine in appCaptureEngines.values { await engine.stop() }
                appCaptureEngines.removeAll()
                appImages.removeAll()
                for bundleID in selectedBundleIDs {
                    let engine = LiveCaptureEngine()
                    engine.onFrame = { image in
                        appImages[bundleID] = image
                        if capturedImage == nil || selectedAppBundleID == bundleID { capturedImage = image }
                    }
                    engine.onError = { error in
                        status = "En appfångst stoppades."
                        errorMessage = error.localizedDescription
                    }
                    appCaptureEngines[bundleID] = engine
                    try await engine.start(
                        displayID: selectedDisplayID,
                        selection: .applications(bundleIdentifiers: [bundleID]),
                        framesPerSecond: 3
                    )
                }
            }
            isLiveCapture = true
            capturedImage = nil
            if captureSourceMode == .applications, let first = selectedBundleIDs.sorted().first {
                selectedAppBundleID = first
                capturedImage = appImages[first]
            }
            status = captureSourceMode == .display
                ? "Livefångst aktiv: hela skärmen uppdateras tre gånger per sekund."
                : "Livefångst aktiv: \(selectedBundleIDs.count) valda appar på skärmen."
            draftRegionRect = nil
        } catch {
            isLiveCapture = false
            permissionNeeded = !CGPreflightScreenCaptureAccess()
            status = "Livefångsten kunde inte starta. Kontrollera behörighet och valda appar."
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func stopLiveCapture() async {
        await liveCaptureEngine.stop()
        for engine in appCaptureEngines.values { await engine.stop() }
        appCaptureEngines.removeAll()
        isLiveCapture = false
        status = "Livefångsten är pausad. Senaste bilden finns kvar."
    }

    private func addDraftRegion() {
        guard let draftRegionRect, let currentSourceID else { return }
        let cleanedName = regionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = cleanedName.isEmpty ? "Sökruta \(regions.count + 1)" : cleanedName
        if let editingRegionID, let index = regions.firstIndex(where: { $0.id == editingRegionID }) {
            regions[index].name = name
            regions[index].tint = regionTint
            regions[index].rect = draftRegionRect
            regionResults.removeValue(forKey: editingRegionID)
            selectedRegionID = editingRegionID
        } else {
            let region = DetectorRegion(name: name, tint: regionTint, sourceID: currentSourceID, rect: draftRegionRect)
            regions.append(region)
            selectedRegionID = region.id
        }
        editingRegionID = nil
        self.draftRegionRect = nil
        regionName = "Sökruta \(regions.count + 1)"
    }

    @MainActor
    private func scanRegion(id: UUID) {
        guard let capturedImage, let region = regions.first(where: { $0.id == id }), region.isEnabled else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        do {
            regionResults[id] = try scanRegion(in: capturedImage, region: region.rect, settings: region.settings)
            status = "Sökning klar i \(region.name)."
        } catch {
            regionResults[id] = RegionScanOutput(summary: error.localizedDescription, details: nil, matched: false, lines: [])
            status = "Sökningen i \(region.name) misslyckades."
        }
    }

    private func scanRegion(in image: CGImage, region: CGRect, settings: DetectorRuleSettings) throws -> RegionScanOutput {
        switch settings.mode {
        case .text:
            let lines = try recognizeSelectedText(in: image, region: region)
            let text = lines.map(\.text).joined(separator: "\n")
            if settings.textQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return RegionScanOutput(
                    summary: lines.isEmpty ? "Ingen text hittades i rutan." : "Text hittades i rutan.",
                    details: nil,
                    matched: !lines.isEmpty,
                    lines: lines
                )
            }
            let query = settings.textQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let matched = settings.textMatchKind == .exact
                ? text.compare(query, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                : text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            return RegionScanOutput(summary: matched ? "Träff: texten hittades." : "Ingen textmatchning.", details: nil, matched: matched, lines: lines)

        case .number:
            let lines = try recognizeSelectedText(in: image, region: region, numericContent: true)
            let query = IVSearch.canonicalInteger(settings.numberQuery) ?? ""
            let values = lines.flatMap { IVSearch.parseValues(from: $0.text) }
            let matched = !query.isEmpty && values.contains(query)
            return RegionScanOutput(
                summary: matched ? "Träff: \(query) hittades." : "Värdet \(query) hittades inte.",
                details: nil,
                matched: matched,
                lines: lines
            )

        case .ivValues:
            let lines = try recognizeSelectedText(in: image, region: region, numericContent: true)
            let values = try IVSearch.parseSixValues(from: lines.map(\.text).joined(separator: " "))
            let rule: IVSearchRule
            switch settings.ivRuleKind {
            case .exact:
                rule = .exact(try IVSearch.parseSixValues(from: settings.exactIVInput))
            case .parity:
                rule = .parity(try IVSearch.parseParityPattern(settings.parityPattern))
            case .count:
                guard let target = IVSearch.canonicalInteger(settings.ivCountValue) else {
                    throw IVSearchError.invalidIntegerToken(settings.ivCountValue)
                }
                rule = .count(value: target, comparison: settings.ivCountComparison, quantity: settings.ivMinimumCount)
            }
            let matched = try IVSearch.matches(values, rule: rule)
            return RegionScanOutput(
                summary: "IV \(values.joined(separator: " ")) · \(matched ? "träff" : "ingen träff")",
                details: nil,
                matched: matched,
                lines: lines
            )

        case .stars:
            let selectedColors = Set(settings.selectedStars.map(\.markerColor))
            let analysis = ColorMatch.findPresetColors(in: image, region: region, selectedColors: selectedColors)
            let allSelectedFound = !settings.selectedStars.isEmpty && settings.selectedStars.allSatisfy {
                analysis.counts[$0.markerColor, default: 0] >= analysis.requiredPixelCount
            }
            let matched = settings.requireAllStars ? allSelectedFound : analysis.matched
            let details = StarMark.allCases
                .filter { settings.selectedStars.contains($0) }
                .map { "\($0.rawValue): \(analysis.counts[$0.markerColor, default: 0])" }
                .joined(separator: " · ")
            let selectedFound = StarMark.allCases
                .filter { settings.selectedStars.contains($0) && analysis.counts[$0.markerColor, default: 0] > 0 }
                .map(\.rawValue)
            let summary = matched
                ? "Träff: \(selectedFound.joined(separator: ", "))."
                : selectedFound.isEmpty
                    ? "Ingen vald stjärnfärg hittades."
                    : "Hittade \(selectedFound.joined(separator: ", ")), men färgtröskeln nåddes inte."
            return RegionScanOutput(summary: summary, details: "Sum: \(analysis.selectedPixelCount)/\(analysis.requiredPixelCount) px · \(details)", matched: matched, lines: [])

        case .gender:
            let selectedColors = Set(settings.selectedGenders.map(\.markerColor))
            let analysis = ColorMatch.findPresetColors(in: image, region: region, selectedColors: selectedColors)
            let allSelectedFound = !settings.selectedGenders.isEmpty && settings.selectedGenders.allSatisfy {
                analysis.counts[$0.markerColor, default: 0] >= analysis.requiredPixelCount
            }
            let matched = settings.requireAllGenders ? allSelectedFound : analysis.matched
            let details = GenderMark.allCases
                .filter { settings.selectedGenders.contains($0) }
                .map { "\($0.rawValue): \(analysis.counts[$0.markerColor, default: 0])" }
                .joined(separator: " · ")
            let selectedFound = GenderMark.allCases
                .filter { settings.selectedGenders.contains($0) && analysis.counts[$0.markerColor, default: 0] > 0 }
                .map(\.rawValue)
            let summary = matched
                ? "Träff: \(selectedFound.joined(separator: ", "))."
                : selectedFound.isEmpty
                    ? "Ingen vald könsfärg hittades."
                    : "Hittade \(selectedFound.joined(separator: ", ")), men färgtröskeln nåddes inte."
            return RegionScanOutput(summary: summary, details: "Sum: \(analysis.selectedPixelCount)/\(analysis.requiredPixelCount) px · \(details)", matched: matched, lines: [])

        case .customColor:
            let result = colorMatch(in: image, region: region, color: settings.customColor, tolerance: settings.colorTolerance)
            let summary = result.matched
                ? "Färgen hittades (\(Int(result.matchRatio * 100))% av pixlarna)."
                : "Färgen hittades inte (\(result.matchingPixelCount) matchande pixlar av \(result.sampledPixelCount))."
            return RegionScanOutput(summary: summary, details: nil, matched: result.matched, lines: [])
        }
    }

    private func canonicalInteger(_ text: String) -> String {
        IVSearch.canonicalInteger(text) ?? ""
    }

    private func recognizeSelectedText(in image: CGImage, region: CGRect, numericContent: Bool = false) throws -> [RecognizedLine] {
        try captureService.recognizeText(in: image, normalizedTopLeftRegion: region, numericContent: numericContent)
    }

    private func colorMatch(in image: CGImage, region: CGRect, color: Color, tolerance: Double) -> ColorMatchResult {
        let rgb = rgbColor(from: color)
        return ColorMatch.findMatches(
            in: image,
            region: region,
            target: rgb,
            tolerance: tolerance,
            minimumMatchRatio: 0.006,
            minimumPixelCount: 12
        )
    }

    private func rgbColor(from color: Color) -> RGBColor {
        let nsColor = NSColor(color).usingColorSpace(.sRGB) ?? .orange
        return RGBColor(
            red: Double(nsColor.redComponent),
            green: Double(nsColor.greenComponent),
            blue: Double(nsColor.blueComponent)
        )
    }

    private func openScreenCaptureSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func pickColorFromScreen(regionID: UUID) {
        NSColorSampler().show { pickedColor in
            guard let pickedColor, let rgb = pickedColor.usingColorSpace(.sRGB),
                  let index = regions.firstIndex(where: { $0.id == regionID }) else { return }
            regions[index].settings.customColor = Color(nsColor: rgb)
        }
    }
}

private struct RegionPickerView: View {
    let image: CGImage
    let regions: [DetectorRegion]
    @Binding var draftSelection: CGRect?
    let selectedRegionID: UUID?
    let zoom: Double
    let offset: CGSize
    let onZoom: (Double) -> Void
    let onPan: (CGSize) -> Void
    let draftTint: Color
    let draftLabel: String

    var body: some View {
        GeometryReader { proxy in
            let fittedRect = aspectFitRect(
                imageSize: CGSize(width: image.width, height: image.height),
                in: proxy.size
            )
            let imageRect = CGRect(
                x: proxy.size.width / 2 - fittedRect.width * zoom / 2 + offset.width,
                y: proxy.size.height / 2 - fittedRect.height * zoom / 2 + offset.height,
                width: fittedRect.width * zoom,
                height: fittedRect.height * zoom
            )

            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.88)
                Image(nsImage: NSImage(
                    cgImage: image,
                    size: NSSize(width: image.width, height: image.height)
                ))
                .resizable()
                .scaledToFit()
                .frame(width: imageRect.width, height: imageRect.height)
                .position(x: imageRect.midX, y: imageRect.midY)

                ForEach(regions) { region in
                    selectionOverlay(
                        region.rect,
                        tint: region.tint,
                        label: region.name,
                        isSelected: region.id == selectedRegionID,
                        in: imageRect
                    )
                }
                if let draftSelection {
                    selectionOverlay(
                        draftSelection,
                        tint: draftTint,
                        label: draftLabel,
                        isSelected: true,
                        in: imageRect
                    )
                }
                RegionPointerView(
                    onSelection: { start, end in
                        guard let first = normalizedPoint(start, in: imageRect),
                              let last = normalizedPoint(end, in: imageRect) else { return }
                        let rect = normalizedRect(from: first, to: last)
                        draftSelection = rect.width > 0.008 && rect.height > 0.008 ? rect : nil
                    },
                    onPan: onPan,
                    onZoom: onZoom
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(.black)
    }

    @ViewBuilder
    private func selectionOverlay(
        _ region: CGRect,
        tint: Color,
        label: String,
        isSelected: Bool,
        in imageRect: CGRect
    ) -> some View {
        let rect = CGRect(
            x: imageRect.minX + region.minX * imageRect.width,
            y: imageRect.minY + region.minY * imageRect.height,
            width: region.width * imageRect.width,
            height: region.height * imageRect.height
        )

        Rectangle()
            .fill(tint.opacity(0.13))
            .overlay(Rectangle().stroke(tint, lineWidth: isSelected ? 2.5 : 1.5))
            .overlay(alignment: .topLeading) {
                Text(label)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(tint, in: RoundedRectangle(cornerRadius: 4))
                    .offset(x: 3, y: 3)
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }

    private func aspectFitRect(imageSize: CGSize, in size: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, size.width > 0, size.height > 0 else {
            return .zero
        }
        let scale = min(size.width / imageSize.width, size.height / imageSize.height)
        let fittedSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (size.width - fittedSize.width) / 2,
            y: (size.height - fittedSize.height) / 2,
            width: fittedSize.width,
            height: fittedSize.height
        )
    }

    private func normalizedPoint(_ point: CGPoint, in imageRect: CGRect) -> CGPoint? {
        guard imageRect.contains(point), imageRect.width > 0, imageRect.height > 0 else {
            return nil
        }
        return CGPoint(
            x: min(1, max(0, (point.x - imageRect.minX) / imageRect.width)),
            y: min(1, max(0, (point.y - imageRect.minY) / imageRect.height))
        )
    }

    private func normalizedRect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }
}

private struct MacroWorkspaceGrid: View {
    var body: some View {
        Canvas(opaque: false, colorMode: .linear) { context, size in
            let spacing: CGFloat = 22
            var dots = Path()
            stride(from: CGFloat(10), through: size.width, by: spacing).forEach { x in
                stride(from: CGFloat(10), through: size.height, by: spacing).forEach { y in
                    dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                }
            }
            context.fill(dots, with: .color(.secondary.opacity(0.14)))
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .accessibilityHidden(true)
    }
}

private struct RegionPointerView: NSViewRepresentable {
    let onSelection: (CGPoint, CGPoint) -> Void
    let onPan: (CGSize) -> Void
    let onZoom: (Double) -> Void

    func makeNSView(context: Context) -> RegionPointerNSView {
        let view = RegionPointerNSView()
        view.onSelection = onSelection
        view.onPan = onPan
        view.onZoom = onZoom
        return view
    }

    func updateNSView(_ view: RegionPointerNSView, context: Context) {
        view.onSelection = onSelection
        view.onPan = onPan
        view.onZoom = onZoom
    }
}

private final class RegionPointerNSView: NSView {
    var onSelection: ((CGPoint, CGPoint) -> Void)?
    var onPan: ((CGSize) -> Void)?
    var onZoom: ((Double) -> Void)?
    private var leftStart: CGPoint?
    private var previousRightPoint: CGPoint?

    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func topLeftPoint(_ event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x, y: bounds.height - point.y)
    }

    override func mouseDown(with event: NSEvent) {
        leftStart = topLeftPoint(event)
    }

    override func mouseUp(with event: NSEvent) {
        if let leftStart {
            onSelection?(leftStart, topLeftPoint(event))
        }
        leftStart = nil
    }

    override func rightMouseDown(with event: NSEvent) {
        previousRightPoint = topLeftPoint(event)
    }

    override func rightMouseDragged(with event: NSEvent) {
        let point = topLeftPoint(event)
        if let previousRightPoint {
            onPan?(CGSize(width: point.x - previousRightPoint.x, height: point.y - previousRightPoint.y))
        }
        previousRightPoint = point
    }

    override func rightMouseUp(with event: NSEvent) {
        previousRightPoint = nil
    }

    override func scrollWheel(with event: NSEvent) {
        let rightButtonIsHeld = (NSEvent.pressedMouseButtons & (1 << 1)) != 0
        if rightButtonIsHeld {
            onZoom?(Double(event.scrollingDeltaY) * 0.015)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
