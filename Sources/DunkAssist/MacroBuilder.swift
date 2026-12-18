import AppKit
import Combine
import CoreGraphics
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

enum MacroCategory: String, CaseIterable, Identifiable {
    case events = "Händelser"
    case control = "Styrning"
    case detector = "Detektor"
    case mouse = "Mus"
    case keyboard = "Tangentbord"
    case sound = "Ljud"
    case comments = "Kommentarer"
    case variables = "Variabler"
    case operators = "Operatorer"
    case myBlocks = "Mina block"
    var id: String { rawValue }
}

enum MacroBlockKind: String, CaseIterable, Codable, Identifiable {
    case eventStart = "När makrot startas"
    case eventHotkey = "När tangent trycks ned"
    case eventMessage = "När meddelande tas emot"
    case wait = "Vänta"
    case waitUntil = "Vänta tills"
    case click = "Musklick"
    case clickLeft = "Vänsterklick"
    case clickRight = "Högerklick"
    case drag = "Dra mus"
    case move = "Flytta mus"
    case keyPress = "Tryck tangent"
    case keyHold = "Håll tangent"
    case keyRelease = "Släpp tangent"
    case playSound = "Spela ljud"
    case comment = "Kommentar"
    case repeatUntilKey = "Upprepa tills tangent trycks"
    case overlayButton = "Overlayknapp"
    case scan = "Skanna ruta"
    case scanText = "Skanna text"
    case scanColor = "Skanna färg"
    case scanGender = "Skanna kön"
    case scanStar = "Skanna stjärna"
    case scanNumber = "Skanna siffra"
    case scanCombination = "Skanna sifferkombination"
    case ifMatch = "Om"
    case elseBranch = "Annars"
    case repeatCount = "Upprepa"
    case repeatUntil = "Upprepa tills"
    case forever = "För alltid"
    case stop = "Stoppa"
    case sendMessage = "Skicka meddelande"
    case showNotification = "Visa notis"
    case setVariable = "Sätt variabel"
    case changeVariable = "Ändra variabel"
    case readVariable = "Läs variabel"
    case andCondition = "Och"
    case orCondition = "Eller"
    case notCondition = "Inte"
    case contains = "Innehåller"
    case equals = "Är lika med"
    case greaterThan = "Större än"
    case lessThan = "Mindre än"
    case textValue = "Textvärde"
    case numberValue = "Siffervärde"
    case callFunction = "Anropa mitt block"
    // Legacy blocks retained so saved projects continue to load.
    case elifCondition = "ELIF-villkor"

    var id: String { rawValue }

    var category: MacroCategory {
        switch self {
        case .wait, .waitUntil, .ifMatch, .elseBranch, .repeatCount, .repeatUntil, .repeatUntilKey, .forever, .stop, .elifCondition: .control
        case .click, .clickLeft, .clickRight, .drag, .move: .mouse
        case .keyPress, .keyHold, .keyRelease: .keyboard
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination: .detector
        case .setVariable, .changeVariable, .readVariable: .variables
        case .andCondition, .orCondition, .notCondition, .contains, .equals, .greaterThan, .lessThan, .textValue, .numberValue: .operators
        case .callFunction: .myBlocks
        case .eventStart, .eventHotkey, .eventMessage, .sendMessage, .showNotification, .overlayButton: .events
        case .playSound: .sound
        case .comment: .comments
        }
    }

    var symbol: String {
        switch self {
        case .wait: "hourglass"
        case .waitUntil: "hourglass.circle"
        case .click, .clickLeft, .clickRight: "cursorarrow.click"
        case .drag: "hand.draw"
        case .move: "cursorarrow"
        case .keyPress, .keyHold, .keyRelease: "keyboard"
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination: "viewfinder"
        case .ifMatch: "arrow.triangle.branch"
        case .elseBranch: "arrow.turn.down.right"
        case .repeatCount: "repeat"
        case .repeatUntil: "repeat.circle"
        case .forever: "infinity"
        case .stop: "stop.fill"
        case .sendMessage, .eventMessage: "message"
        case .showNotification: "bell.badge"
        case .eventStart: "flag.fill"
        case .eventHotkey: "keyboard"
        case .setVariable, .changeVariable, .readVariable: "curlybraces"
        case .andCondition: "and"
        case .orCondition: "or"
        case .notCondition: "exclamationmark"
        case .contains, .equals, .greaterThan, .lessThan: "equal"
        case .textValue: "textformat"
        case .numberValue: "number"
        case .callFunction: "shippingbox"
        case .playSound: "speaker.wave.2"
        case .comment: "text.bubble"
        case .repeatUntilKey: "keyboard.badge.ellipsis"
        case .overlayButton: "rectangle.inset.filled"
        case .elifCondition: "arrow.turn.down.right"
        }
    }

    var isExpression: Bool {
        switch self {
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination,
             .andCondition, .orCondition, .notCondition, .contains, .equals, .greaterThan, .lessThan,
             .textValue, .numberValue, .readVariable: true
        default: false
        }
    }

    var inputSlots: [String] {
        switch self {
        case .ifMatch, .repeatUntil, .waitUntil: ["condition"]
        case .andCondition, .orCondition, .contains, .equals, .greaterThan, .lessThan: ["left", "right"]
        case .notCondition: ["value"]
        case .setVariable, .changeVariable: ["value"]
        default: []
        }
    }

    var isDetector: Bool {
        switch self {
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination: true
        default: false
        }
    }

    var isEventToken: Bool { self == .eventStart || self == .eventHotkey || self == .eventMessage }
}

struct MacroBranch: Identifiable, Codable, Equatable {
    var id = UUID()
    var conditionRegion = ""
    var condition: MacroBlock?
    var blocks: [MacroBlock] = []

    private enum CodingKeys: String, CodingKey { case id, conditionRegion, condition, blocks }
    init() {}
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        conditionRegion = try values.decodeIfPresent(String.self, forKey: .conditionRegion) ?? ""
        condition = try values.decodeIfPresent(MacroBlock.self, forKey: .condition)
        blocks = try values.decodeIfPresent([MacroBlock].self, forKey: .blocks) ?? []
    }
}

struct MacroBlock: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: MacroBlockKind
    var values: [String: String] = [:]
    var inputs: [String: MacroBlock] = [:]
    // Kept as typed fields for compatibility with existing saved projects.
    var seconds = 1.0
    var x = 0.5
    var y = 0.5
    var displayID: UInt32?
    var key = "W"
    var holdUntilRelease = false
    var mouseButton = "Vänster"
    var regionName = ""
    var repeats = 2
    var repeatsForever = false
    var children: [MacroBlock] = []
    var elseChildren: [MacroBlock] = []
    var andRegions: [String] = []
    var elifBranches: [MacroBranch] = []

    init(kind: MacroBlockKind) {
        self.kind = kind
        switch kind {
        case .wait, .waitUntil: values["amount"] = "1"
        case .repeatCount: values["count"] = "2"
        case .move, .drag:
            values["x"] = "0.5"; values["y"] = "0.5"
            values["afterDelay"] = "0"; values["afterDelayUnit"] = "ms"
        case .click, .clickLeft, .clickRight, .keyPress, .keyHold, .keyRelease:
            values["afterDelay"] = "0"; values["afterDelayUnit"] = "ms"
            values["repeatTimes"] = "1"; values["repeatDelay"] = "0"; values["repeatDelayUnit"] = "ms"
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination: values["region"] = ""
        case .setVariable, .changeVariable, .readVariable: values["variable"] = "värde"
        case .contains, .equals, .greaterThan, .lessThan: values["leftText"] = ""; values["rightText"] = ""
        case .textValue: values["value"] = "text"
        case .numberValue: values["value"] = "0"
        case .sendMessage: values["message"] = "Klart"
        case .showNotification: values["title"] = "DunkAssist"; values["message"] = "Klart"
        case .playSound: values["source"] = "preset"; values["soundName"] = "Glass"; values["path"] = ""
        case .comment: values["text"] = "Skriv en kommentar"; values["color"] = "Gul"; values["fontSize"] = "14"
        case .repeatUntilKey: values["key"] = "SPACE"
        case .overlayButton: values["title"] = "Klar"
        case .callFunction: values["functionID"] = ""
        default: break
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, values, inputs, seconds, x, y, displayID, key, holdUntilRelease, mouseButton, regionName, repeats, repeatsForever
        case children, elseChildren, andRegions, elifBranches
    }

    init(from decoder: Decoder) throws {
        let decoded = try decoder.container(keyedBy: CodingKeys.self)
        id = try decoded.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try decoded.decode(MacroBlockKind.self, forKey: .kind)
        values = try decoded.decodeIfPresent([String: String].self, forKey: .values) ?? [:]
        inputs = try decoded.decodeIfPresent([String: MacroBlock].self, forKey: .inputs) ?? [:]
        seconds = try decoded.decodeIfPresent(Double.self, forKey: .seconds) ?? 1
        x = try decoded.decodeIfPresent(Double.self, forKey: .x) ?? 0.5
        y = try decoded.decodeIfPresent(Double.self, forKey: .y) ?? 0.5
        displayID = try decoded.decodeIfPresent(UInt32.self, forKey: .displayID)
        key = try decoded.decodeIfPresent(String.self, forKey: .key) ?? "W"
        holdUntilRelease = try decoded.decodeIfPresent(Bool.self, forKey: .holdUntilRelease) ?? false
        mouseButton = try decoded.decodeIfPresent(String.self, forKey: .mouseButton) ?? "Vänster"
        regionName = try decoded.decodeIfPresent(String.self, forKey: .regionName) ?? ""
        repeats = try decoded.decodeIfPresent(Int.self, forKey: .repeats) ?? 2
        repeatsForever = try decoded.decodeIfPresent(Bool.self, forKey: .repeatsForever) ?? false
        children = try decoded.decodeIfPresent([MacroBlock].self, forKey: .children) ?? []
        elseChildren = try decoded.decodeIfPresent([MacroBlock].self, forKey: .elseChildren) ?? []
        andRegions = try decoded.decodeIfPresent([String].self, forKey: .andRegions) ?? []
        elifBranches = try decoded.decodeIfPresent([MacroBranch].self, forKey: .elifBranches) ?? []
    }

    func deepCopy() -> MacroBlock {
        var copy = self
        copy.id = UUID()
        copy.inputs = inputs.mapValues { $0.deepCopy() }
        copy.children = children.map { $0.deepCopy() }
        copy.elseChildren = elseChildren.map { $0.deepCopy() }
        copy.elifBranches = elifBranches.map { branch in
            var result = branch
            result.id = UUID()
            result.condition = branch.condition?.deepCopy()
            result.blocks = branch.blocks.map { $0.deepCopy() }
            return result
        }
        return copy
    }
}

enum MacroTriggerKind: String, CaseIterable, Codable, Identifiable {
    case startButton = "När makrot startas"
    case hotkey = "När tangent trycks ned"
    case message = "När meddelande tas emot"
    var id: String { rawValue }
}

struct MacroScript: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var trigger: MacroTriggerKind = .startButton
    var triggerValue = "Ctrl+Shift+1"
    var blocks: [MacroBlock] = []
    var canvasX = 24.0
    var canvasY = 24.0

    private enum CodingKeys: String, CodingKey { case id, name, trigger, triggerValue, blocks, canvasX, canvasY }
    init(id: UUID = UUID(), name: String, trigger: MacroTriggerKind = .startButton, triggerValue: String = "Ctrl+Shift+1", blocks: [MacroBlock] = [], canvasX: Double = 24, canvasY: Double = 24) {
        self.id = id; self.name = name; self.trigger = trigger; self.triggerValue = triggerValue
        self.blocks = blocks; self.canvasX = canvasX; self.canvasY = canvasY
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Skript"
        trigger = try c.decodeIfPresent(MacroTriggerKind.self, forKey: .trigger) ?? .startButton
        triggerValue = try c.decodeIfPresent(String.self, forKey: .triggerValue) ?? "Ctrl+Shift+1"
        blocks = try c.decodeIfPresent([MacroBlock].self, forKey: .blocks) ?? []
        canvasX = try c.decodeIfPresent(Double.self, forKey: .canvasX) ?? 24
        canvasY = try c.decodeIfPresent(Double.self, forKey: .canvasY) ?? 24
    }
}

struct MacroFunction: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var blocks: [MacroBlock] = []
}

struct MacroRegionOption: Identifiable {
    var id: UUID
    var name: String
    var title: String
}

struct SavedMacro: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var scripts: [MacroScript]
    var functions: [MacroFunction] = []

    private enum CodingKeys: String, CodingKey { case id, name, scripts, functions, blocks }

    init(id: UUID = UUID(), name: String, scripts: [MacroScript], functions: [MacroFunction] = []) {
        self.id = id; self.name = name; self.scripts = scripts; self.functions = functions
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? "Nytt makro"
        functions = try values.decodeIfPresent([MacroFunction].self, forKey: .functions) ?? []
        if let existing = try values.decodeIfPresent([MacroScript].self, forKey: .scripts) {
            scripts = existing
        } else {
            let oldBlocks = try values.decodeIfPresent([MacroBlock].self, forKey: .blocks) ?? []
            scripts = [MacroScript(name: "Start", blocks: oldBlocks)]
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(name, forKey: .name)
        try values.encode(scripts, forKey: .scripts)
        try values.encode(functions, forKey: .functions)
    }
}

@MainActor
final class MacroRunner: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var isPaused = false
    @Published private(set) var isArmed = false
    @Published var status = "Redo"
    @Published private(set) var activeBlockIDs: Set<UUID> = []
    @Published private(set) var activeLoopIDs: Set<UUID> = []
    @Published private(set) var logLines: [String] = []
    @Published var loggingEnabled = UserDefaults.standard.object(forKey: "DunkAssist.macro.loggingEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(loggingEnabled, forKey: "DunkAssist.macro.loggingEnabled") }
    }

    private var stopRequested = false
    private var scripts: [MacroScript] = []
    private var functions: [MacroFunction] = []
    private var variables: [String: String] = [:]
    private var scanHandler: ((MacroBlock) async -> Bool)?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var pressedKeys: Set<String> = []
    private var heldKeyCodes: Set<CGKeyCode> = []
    private var runTasks: [UUID: Task<Void, Never>] = [:]

    func arm(_ scripts: [MacroScript], functions: [MacroFunction], scanHandler: @escaping (MacroBlock) async -> Bool) {
        stopAll()
        self.scripts = scripts
        self.functions = functions
        self.scanHandler = scanHandler
        variables.removeAll()
        logLines.removeAll()
        overlayPressed = false
        stopRequested = false
        isPaused = false
        isArmed = true
        let starters = scripts.filter { $0.trigger == .startButton }
        if starters.isEmpty { status = "Redo – väntar på händelse" }
        for script in starters { launch(script) }
    }

    func start(_ blocks: [MacroBlock], scanHandler: @escaping (String) async -> Bool) {
        let script = MacroScript(name: "Start", blocks: blocks)
        arm([script], functions: []) { block in await scanHandler(block.regionName) }
    }

    func pauseOrResume() {
        guard isArmed else { return }
        isPaused.toggle()
        status = isPaused ? "Pausat" : (isRunning ? "Kör makro" : "Redo – väntar på händelse")
    }

    func stop() { stopAll() }

    private func stopAll() {
        stopRequested = true
        isPaused = false
        runTasks.values.forEach { $0.cancel() }
        runTasks.removeAll()
        releaseAllHeldKeys()
        isRunning = false
        isArmed = false
        activeBlockIDs.removeAll()
        activeLoopIDs.removeAll()
        overlayPressed = false
        MacroControlPanel.shared.close()
        status = "Stoppat"
    }

    func installHotkeys() {
        guard globalKeyMonitor == nil, localKeyMonitor == nil else { return }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            Task { @MainActor [weak self] in self?.handleKeyEvent(event) }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            self?.handleKeyEvent(event)
            return event
        }
    }

    func removeHotkeys() {
        if let globalKeyMonitor { NSEvent.removeMonitor(globalKeyMonitor) }
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        globalKeyMonitor = nil
        localKeyMonitor = nil
    }

    private func handleHotkey(_ event: NSEvent) {
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains([.control, .shift]), key == "p" { pauseOrResume(); return }
        if flags.contains([.control, .shift]), key == "s" { stopAll(); return }
        guard isArmed else { return }
        for script in scripts where script.trigger == .hotkey && shortcutMatches(script.triggerValue, key: key, flags: flags) {
            launch(script)
        }
    }

    private func handleKeyEvent(_ event: NSEvent) {
        let key: String
        switch event.keyCode {
        case 49: key = "SPACE"
        case 36: key = "ENTER"
        case 53: key = "ESC"
        default: key = (event.charactersIgnoringModifiers ?? "").uppercased()
        }
        if !key.isEmpty {
            if event.type == .keyDown { pressedKeys.insert(key) } else { pressedKeys.remove(key) }
        }
        if event.type == .keyDown { handleHotkey(event) }
    }

    private func log(_ message: String) {
        guard loggingEnabled else { return }
        logLines.append("Rad \(logLines.count + 1): \(message)")
        if logLines.count > 500 { logLines.removeFirst(logLines.count - 500) }
    }

    func clearLog() { logLines.removeAll() }

    func overlayButtonWasPressed() { overlayPressed = true }
    private var overlayPressed = false

    private func shortcutMatches(_ value: String, key: String, flags: NSEvent.ModifierFlags) -> Bool {
        let parts = value.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard let expectedKey = parts.last, expectedKey == key else { return false }
        let modifiers = Set(parts.dropLast())
        let expectsControl = modifiers.contains("ctrl") || modifiers.contains("control")
        let expectsShift = modifiers.contains("shift")
        let expectsCommand = modifiers.contains("cmd") || modifiers.contains("command")
        let expectsOption = modifiers.contains("option") || modifiers.contains("alt")
        return flags.contains(.control) == expectsControl
            && flags.contains(.shift) == expectsShift
            && flags.contains(.command) == expectsCommand
            && flags.contains(.option) == expectsOption
    }

    private func launch(_ script: MacroScript) {
        guard isArmed, !stopRequested else { return }
        let id = UUID()
        isRunning = true
        status = "Kör: \(script.name)"
        let task = Task { [weak self] in
            guard let self else { return }
            await self.execute(script.blocks)
            self.releaseAllHeldKeys()
            self.runTasks[id] = nil
            self.isRunning = !self.runTasks.isEmpty
            if self.stopRequested { self.status = "Stoppat" }
            else if self.isRunning { self.status = "Kör makro" }
            else if self.isArmed { self.status = "Redo – väntar på händelse" }
        }
        runTasks[id] = task
    }

    private func receiveMessage(_ message: String) {
        guard isArmed else { return }
        for script in scripts where script.trigger == .message && script.triggerValue == message {
            launch(script)
        }
    }

    private func execute(_ blocks: [MacroBlock]) async {
        var index = 0
        while index < blocks.count {
            await waitUntilRunning()
            if stopRequested { break }
            let block = blocks[index]
            activeBlockIDs = [block.id]
            log(logDescription(block))
            await Task.yield()
            switch block.kind {
            case .wait:
                await sleep(duration(for: block))
            case .waitUntil:
                while !stopRequested {
                    if await evaluate(block.inputs["condition"], fallback: false) { break }
                    await waitUntilRunning()
                    try? await Task.sleep(for: .milliseconds(50))
                }
            case .click, .clickLeft, .clickRight:
                let button: CGMouseButton = block.kind == .clickRight || block.mouseButton == "Höger" ? .right : .left
                for actionIndex in 0..<max(1, Int(block.values["repeatTimes"] ?? "1") ?? 1) {
                    click(button)
                    if actionIndex < max(1, Int(block.values["repeatTimes"] ?? "1") ?? 1) - 1 { await repeatDelay(for: block) }
                }
                await actionDelay(for: block)
            case .drag:
                await drag(block)
                await actionDelay(for: block)
            case .move:
                await moveMouse(x: coordinate(block, key: "x", fallback: block.x), y: coordinate(block, key: "y", fallback: block.y), displayID: block.displayID)
                await actionDelay(for: block)
            case .keyPress:
                for actionIndex in 0..<max(1, Int(block.values["repeatTimes"] ?? "1") ?? 1) {
                    tapKey(block.values["key"] ?? block.key)
                    if actionIndex < max(1, Int(block.values["repeatTimes"] ?? "1") ?? 1) - 1 { await repeatDelay(for: block) }
                }
                await actionDelay(for: block)
            case .keyHold:
                let key = block.values["key"] ?? block.key
                if block.holdUntilRelease {
                    setKey(key, down: true)
                } else {
                    await holdKey(key, seconds: duration(for: block))
                    await actionDelay(for: block)
                }
            case .keyRelease:
                setKey(block.values["key"] ?? block.key, down: false)
                await actionDelay(for: block)
            case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination:
                _ = await scanHandler?(block) ?? false
            case .ifMatch:
                let matched = await ifCondition(block)
                if matched {
                    await execute(block.children)
                    if index + 1 < blocks.count, blocks[index + 1].kind == .elseBranch { index += 1 }
                } else if let branch = await matchingElif(in: block) {
                    await execute(branch.blocks)
                    if index + 1 < blocks.count, blocks[index + 1].kind == .elseBranch { index += 1 }
                } else if index + 1 < blocks.count, blocks[index + 1].kind == .elseBranch {
                    await execute(blocks[index + 1].children)
                    index += 1
                } else {
                    await execute(block.elseChildren)
                }
            case .elseBranch:
                await execute(block.children)
            case .repeatCount:
                let amount = block.values["count"].flatMap(Int.init) ?? block.repeats
                activeLoopIDs.insert(block.id)
                if block.repeatsForever {
                    while !stopRequested { await waitUntilRunning(); if stopRequested { break }; await execute(block.children) }
                } else {
                    for _ in 0..<max(0, amount) { await waitUntilRunning(); if stopRequested { break }; await execute(block.children) }
                }
                activeLoopIDs.remove(block.id)
            case .repeatUntil:
                activeLoopIDs.insert(block.id)
                while !stopRequested {
                    if await repeatCondition(block) { break }
                    await waitUntilRunning()
                    if stopRequested { break }
                    await execute(block.children)
                }
                activeLoopIDs.remove(block.id)
            case .repeatUntilKey:
                activeLoopIDs.insert(block.id)
                let key = (block.values["key"] ?? "SPACE").uppercased()
                while !stopRequested && !pressedKeys.contains(key) && !overlayPressed {
                    await waitUntilRunning()
                    if stopRequested || pressedKeys.contains(key) || overlayPressed { break }
                    await execute(block.children)
                    await sleep(0.01)
                }
                activeLoopIDs.remove(block.id)
            case .forever:
                activeLoopIDs.insert(block.id)
                while !stopRequested { await waitUntilRunning(); if stopRequested { break }; await execute(block.children) }
                activeLoopIDs.remove(block.id)
            case .stop:
                stopAll()
                break
            case .sendMessage:
                let message = block.values["message"] ?? "Klart"
                status = "Meddelande: \(message)"
                receiveMessage(message)
            case .showNotification:
                let content = UNMutableNotificationContent()
                content.title = block.values["title"] ?? "DunkAssist"
                content.body = block.values["message"] ?? "Klart"
                let center = UNUserNotificationCenter.current()
                let settings = await center.notificationSettings()
                if settings.authorizationStatus == .notDetermined {
                    _ = try? await center.requestAuthorization(options: [.alert, .sound])
                }
                try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            case .playSound:
                let sound: NSSound?
                if block.values["source"] == "file", let path = block.values["path"], !path.isEmpty {
                    sound = NSSound(contentsOfFile: path, byReference: true)
                } else {
                    let name = block.values["soundName"] ?? "Glass"
                    sound = NSSound(named: NSSound.Name(name))
                }
                sound?.play()
            case .overlayButton:
                overlayPressed = false
                MacroControlPanel.shared.show(title: block.values["title"] ?? "Klar") { [weak self] in self?.overlayButtonWasPressed() }
            case .comment:
                break
            case .setVariable:
                let name = block.values["variable"] ?? "värde"
                variables[name] = await value(block.inputs["value"], fallback: block.values["value"] ?? "0")
            case .changeVariable:
                let name = block.values["variable"] ?? "värde"
                let current = Double(variables[name] ?? "0") ?? 0
                let delta = Double(await value(block.inputs["value"], fallback: block.values["value"] ?? "1")) ?? 0
                variables[name] = String(current + delta)
            case .readVariable, .andCondition, .orCondition, .notCondition, .contains, .equals, .greaterThan, .lessThan, .textValue, .numberValue, .callFunction:
                if block.kind == .callFunction,
                   let id = UUID(uuidString: block.values["functionID"] ?? ""),
                   let function = functions.first(where: { $0.id == id }) {
                    await execute(function.blocks)
                }
            case .elifCondition:
                break
            case .eventStart, .eventHotkey, .eventMessage:
                break
            }
            if stopRequested { break }
            index += 1
        }
        activeBlockIDs = []
    }

    private func logDescription(_ block: MacroBlock) -> String {
        switch block.kind {
        case .keyPress: "Pressing \(block.values["key"] ?? block.key)"
        case .keyHold: "Holding \(block.values["key"] ?? block.key) for \(block.values["amount"] ?? "1") s"
        case .move: "Moving mouse to (\(block.values["x"] ?? "0.5"), \(block.values["y"] ?? "0.5"))"
        case .click, .clickLeft, .clickRight: "Clicking \(block.kind == .clickRight ? "right" : "left") mouse button"
        case .drag: "Dragging mouse to (\(block.values["x"] ?? "0.5"), \(block.values["y"] ?? "0.5"))"
        case .wait: "Waiting \(block.values["amount"] ?? "1") \(block.values["unit"] ?? "s")"
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination: "Scanning \(block.values["region"] ?? block.regionName) for \(block.kind.rawValue)"
        default: block.kind.rawValue
        }
    }

    private func repeatCondition(_ block: MacroBlock) async -> Bool {
        if let condition = block.inputs["condition"] { return await evaluate(condition, fallback: false) }
        guard !block.regionName.isEmpty else { return false }
        return await scanLegacyRegion(block.regionName)
    }

    private func ifCondition(_ block: MacroBlock) async -> Bool {
        if let condition = block.inputs["condition"] { return await evaluate(condition, fallback: false) }
        guard !block.regionName.isEmpty, await scanLegacyRegion(block.regionName) else { return false }
        for name in block.andRegions where !name.isEmpty {
            if !(await scanLegacyRegion(name)) { return false }
        }
        return true
    }

    private func scanLegacyRegion(_ name: String) async -> Bool {
        var block = MacroBlock(kind: .scan)
        block.regionName = name
        block.values["region"] = name
        return await scanHandler?(block) ?? false
    }

    private func matchingElif(in block: MacroBlock) async -> MacroBranch? {
        for branch in block.elifBranches {
            if let condition = block.inputs["elif:\(branch.id.uuidString)"], await evaluate(condition, fallback: false) { return branch }
            if let condition = branch.condition, await evaluate(condition, fallback: false) { return branch }
            if branch.condition == nil, !branch.conditionRegion.isEmpty,
               await scanHandler?(MacroBlock(kind: .scan).setting("region", branch.conditionRegion)) ?? false { return branch }
        }
        return nil
    }

    private func evaluate(_ block: MacroBlock?, fallback: Bool) async -> Bool {
        guard let block else { return fallback }
        switch block.kind {
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination:
            return await scanHandler?(block) ?? false
        case .andCondition:
            let left = await evaluate(block.inputs["left"], fallback: truthy(block.values["leftText"] ?? "false"))
            guard left else { return false }
            return await evaluate(block.inputs["right"], fallback: truthy(block.values["rightText"] ?? "false"))
        case .orCondition:
            let left = await evaluate(block.inputs["left"], fallback: truthy(block.values["leftText"] ?? "false"))
            guard !left else { return true }
            return await evaluate(block.inputs["right"], fallback: truthy(block.values["rightText"] ?? "false"))
        case .notCondition:
            return !(await evaluate(block.inputs["value"], fallback: truthy(block.values["value"] ?? "false")))
        case .contains:
            let left = await value(block.inputs["left"], fallback: block.values["leftText"] ?? "")
            let right = await value(block.inputs["right"], fallback: block.values["rightText"] ?? "")
            return left.localizedCaseInsensitiveContains(right)
        case .equals:
            return await value(block.inputs["left"], fallback: block.values["leftText"] ?? "")
                .localizedCaseInsensitiveCompare(await value(block.inputs["right"], fallback: block.values["rightText"] ?? "")) == .orderedSame
        case .greaterThan, .lessThan:
            let left = Double(await value(block.inputs["left"], fallback: block.values["leftText"] ?? "0")) ?? 0
            let right = Double(await value(block.inputs["right"], fallback: block.values["rightText"] ?? "0")) ?? 0
            return block.kind == .greaterThan ? left > right : left < right
        case .textValue, .numberValue, .readVariable:
            return truthy(await value(block, fallback: ""))
        default:
            return truthy(await value(block, fallback: "false"))
        }
    }

    private func value(_ block: MacroBlock?, fallback: String) async -> String {
        guard let block else { return resolve(fallback) }
        switch block.kind {
        case .textValue, .numberValue: return resolve(block.values["value"] ?? fallback)
        case .readVariable: return variables[block.values["variable"] ?? ""] ?? "0"
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination:
            return await (scanHandler?(block) ?? false) ? "true" : "false"
        case .andCondition, .orCondition, .notCondition, .contains, .equals, .greaterThan, .lessThan:
            return await evaluate(block, fallback: false) ? "true" : "false"
        default: return resolve(block.values["value"] ?? fallback)
        }
    }

    private func resolve(_ string: String) -> String {
        var result = string
        for (name, value) in variables { result = result.replacingOccurrences(of: "{{\(name)}}", with: value) }
        return result
    }

    private func truthy(_ value: String) -> Bool {
        !["", "0", "false", "nej", "no"].contains(value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    private func duration(for block: MacroBlock) -> Double {
        let amount = Double(block.values["amount"] ?? "") ?? block.seconds
        switch block.values["unit"] {
        case "Millisekunder", "ms": return amount / 1000
        case "Minuter", "min": return amount * 60
        default: return amount
        }
    }

    private func actionDelay(for block: MacroBlock) async {
        let amount = Double(block.values["afterDelay"] ?? "0") ?? 0
        let seconds = block.values["afterDelayUnit"] == "s" ? amount : amount / 1000
        if seconds > 0 { await sleep(seconds) }
    }

    private func repeatDelay(for block: MacroBlock) async {
        let amount = Double(block.values["repeatDelay"] ?? "0") ?? 0
        let seconds = block.values["repeatDelayUnit"] == "s" ? amount : amount / 1000
        if seconds > 0 { await sleep(seconds) }
    }

    private func coordinate(_ block: MacroBlock, key: String, fallback: Double) -> Double {
        Double(block.values[key] ?? "") ?? fallback
    }

    private func waitUntilRunning() async {
        while isPaused && !stopRequested { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func sleep(_ seconds: Double) async {
        let deadline = Date().addingTimeInterval(max(0, seconds))
        while Date() < deadline && !stopRequested {
            await waitUntilRunning()
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private func holdKey(_ key: String, seconds: Double) async {
        setKey(key, down: true)
        await sleep(seconds)
        setKey(key, down: false)
    }

    private func tapKey(_ key: String) { setKey(key, down: true); setKey(key, down: false) }

    private func setKey(_ key: String, down: Bool) {
        guard let code = keyCode(for: key) else { return }
        CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)?.post(tap: .cghidEventTap)
        if down { heldKeyCodes.insert(code) } else { heldKeyCodes.remove(code) }
    }

    private func releaseAllHeldKeys() {
        for code in heldKeyCodes {
            CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)?.post(tap: .cghidEventTap)
        }
        heldKeyCodes.removeAll()
    }

    private func moveMouse(x: Double, y: Double, displayID: UInt32?) async {
        let destination = coordinatePoint(x: x, y: y, displayID: displayID)
        let origin = CGEvent(source: nil)?.location ?? destination
        for step in 1...12 {
            if stopRequested { break }
            await waitUntilRunning()
            let progress = CGFloat(step) / 12
            let point = CGPoint(x: origin.x + (destination.x - origin.x) * progress, y: origin.y + (destination.y - origin.y) * progress)
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
            try? await Task.sleep(for: .milliseconds(8))
        }
    }

    private func click(_ button: CGMouseButton) {
        let point = CGEvent(source: nil)?.location ?? .zero
        let downType: CGEventType = button == .right ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = button == .right ? .rightMouseUp : .leftMouseUp
        CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: point, mouseButton: button)?.post(tap: .cghidEventTap)
        CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: point, mouseButton: button)?.post(tap: .cghidEventTap)
    }

    private func drag(_ block: MacroBlock) async {
        let destination = coordinatePoint(x: coordinate(block, key: "x", fallback: block.x), y: coordinate(block, key: "y", fallback: block.y), displayID: block.displayID)
        let origin = CGEvent(source: nil)?.location ?? destination
        let button: CGMouseButton = block.mouseButton == "Höger" ? .right : .left
        let downType: CGEventType = button == .right ? .rightMouseDown : .leftMouseDown
        let dragType: CGEventType = button == .right ? .rightMouseDragged : .leftMouseDragged
        let upType: CGEventType = button == .right ? .rightMouseUp : .leftMouseUp
        CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: origin, mouseButton: button)?.post(tap: .cghidEventTap)
        for step in 1...12 {
            if stopRequested { break }
            await waitUntilRunning()
            let t = CGFloat(step) / 12
            let point = CGPoint(x: origin.x + (destination.x - origin.x) * t, y: origin.y + (destination.y - origin.y) * t)
            CGEvent(mouseEventSource: nil, mouseType: dragType, mouseCursorPosition: point, mouseButton: button)?.post(tap: .cghidEventTap)
            try? await Task.sleep(for: .milliseconds(12))
        }
        CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: destination, mouseButton: button)?.post(tap: .cghidEventTap)
    }

    private func coordinatePoint(x: Double, y: Double, displayID: UInt32?) -> CGPoint {
        let bounds = displayID.map { CGDisplayBounds(CGDirectDisplayID($0)) } ?? CGDisplayBounds(CGMainDisplayID())
        return CGPoint(x: bounds.minX + bounds.width * x, y: bounds.minY + bounds.height * y)
    }

    private func keyCode(for key: String) -> CGKeyCode? {
        let normalized = key.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let codes: [String: CGKeyCode] = ["A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9, "B": 11, "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29, "O": 31, "U": 32, "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46, "SPACE": 49, "ENTER": 36, "ESC": 53, "SHIFT": 56, "LEFT SHIFT": 56, "LEFTSHIFT": 56, "RIGHT SHIFT": 60, "RIGHTSHIFT": 60]
        return codes[normalized]
    }
}

private extension MacroBlock {
    func setting(_ key: String, _ value: String) -> MacroBlock {
        var result = self
        result.values[key] = value
        result.regionName = value
        return result
    }
}

@MainActor
final class MacroStartPanel {
    static let shared = MacroStartPanel()
    private var panel: NSPanel?

    func show(onStart: @escaping () -> Void, onCancel: @escaping () -> Void) {
        panel?.close()
        let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 350, height: 205), styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
        window.title = "Starta makro"
        window.level = .floating
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.center()
        window.contentView = NSHostingView(rootView: MacroStartOverlay(
            onStart: { [weak self] in self?.panel?.close(); onStart() },
            onCancel: { [weak self] in self?.panel?.close(); onCancel() }
        ))
        panel = window
        window.makeKeyAndOrderFront(nil)
    }
}

private struct MacroStartOverlay: View {
    let onStart: () -> Void
    let onCancel: () -> Void
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "play.circle.fill").font(.system(size: 30)).foregroundStyle(.green)
            Text("Makrot är klart att starta").font(.headline)
            Text("Byt till spelvyn innan start. Ctrl+Shift+P pausar och Ctrl+Shift+S stoppar globalt.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack {
                Button("Avbryt", action: onCancel)
                Button("Starta makrot", action: onStart).buttonStyle(.borderedProminent)
            }
        }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
final class MacroControlPanel {
    static let shared = MacroControlPanel()
    private var panel: NSPanel?

    func show(title: String, onPress: @escaping () -> Void) {
        panel?.close()
        let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 190, height: 76), styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
        window.title = "Makroknapp"
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isFloatingPanel = true
        window.center()
        window.contentView = NSHostingView(rootView: Button(title, action: onPress).buttonStyle(.borderedProminent).frame(maxWidth: .infinity, maxHeight: .infinity).padding(12))
        panel = window
        window.makeKeyAndOrderFront(nil)
    }

    func close() { panel?.close(); panel = nil }
}

// MARK: - Scratch-style macro editor model

enum MacroContainer: Equatable {
    case root(UUID)
    case children(UUID)
    case elseChildren(UUID)
    case elifBranch(UUID, UUID)
}

enum MacroDropTarget: Equatable {
    case list(MacroContainer, Int)
    case input(UUID, String)
}

private struct MacroEditorSnapshot {
    var name: String
    var scripts: [MacroScript]
    var functions: [MacroFunction]
}

@MainActor
final class MacroEditorStore: ObservableObject {
    @Published var name = "Nytt makro"
    @Published private(set) var scripts: [MacroScript]
    @Published private(set) var functions: [MacroFunction] = []
    @Published private(set) var savedMacros: [SavedMacro] = []
    @Published var selectedScriptID: UUID?
    @Published var selectedBlockID: UUID?
    @Published private(set) var selectedBlockIDs: Set<UUID> = []
    @Published var status = "Redo"
    @Published var functionName = "Mitt block"
    @Published var standardActionDelay: String
    @Published var standardActionDelayUnit: String

    private var undoStack: [MacroEditorSnapshot] = []
    private var redoStack: [MacroEditorSnapshot] = []

    init() {
        let first = MacroScript(name: "Start")
        scripts = [first]
        selectedScriptID = first.id
        standardActionDelay = UserDefaults.standard.string(forKey: "DunkAssist.macro.defaultActionDelay") ?? "0"
        standardActionDelayUnit = UserDefaults.standard.string(forKey: "DunkAssist.macro.defaultActionDelayUnit") ?? "ms"
    }

    func setStandardActionDelay(_ value: String) {
        standardActionDelay = value
        UserDefaults.standard.set(value, forKey: "DunkAssist.macro.defaultActionDelay")
    }

    func setStandardActionDelayUnit(_ value: String) {
        standardActionDelayUnit = value
        UserDefaults.standard.set(value, forKey: "DunkAssist.macro.defaultActionDelayUnit")
    }

    var selectedScript: MacroScript? { scripts.first(where: { $0.id == selectedScriptID }) }
    var selectedBlock: MacroBlock? { selectedBlockID.flatMap(block(id:)) }

    func load() {
        if let data = UserDefaults.standard.data(forKey: "DunkAssist.savedMacros.v1"),
           let decoded = try? JSONDecoder().decode([SavedMacro].self, from: data) {
            savedMacros = decoded
            if let macro = decoded.first {
                name = macro.name
                scripts = macro.scripts
                functions = macro.functions
                arrangeLegacyScriptsIfNeeded()
                selectedScriptID = scripts.first?.id
            }
        }
        if let sampleURL = Bundle.main.url(forResource: "Egg Test 1", withExtension: "json"),
           let sampleData = try? Data(contentsOf: sampleURL),
           let bundled = try? JSONDecoder().decode([SavedMacro].self, from: sampleData),
           let eggTest = bundled.first,
           !savedMacros.contains(where: { $0.name.caseInsensitiveCompare("Egg Test 1") == .orderedSame }) {
            savedMacros.append(eggTest)
            persist()
        }
        if scripts.isEmpty {
            let first = MacroScript(name: "Start")
            scripts = [first]
            selectedScriptID = first.id
        }
    }

    func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { status = "Ange ett projektnamn."; return }
        name = cleanName
        let saved = SavedMacro(name: cleanName, scripts: scripts, functions: functions)
        if let index = savedMacros.firstIndex(where: { $0.name == cleanName }) { savedMacros[index] = saved }
        else { savedMacros.append(saved) }
        persist()
        status = "Projektet sparades på den här Macen."
    }

    func open(_ macro: SavedMacro) {
        name = macro.name
        scripts = macro.scripts
        arrangeLegacyScriptsIfNeeded()
        functions = macro.functions
        selectedScriptID = scripts.first?.id
        selectedBlockID = nil
        selectedBlockIDs = []
        undoStack.removeAll(); redoStack.removeAll()
        status = "Öppnade \(macro.name)."
    }

    func deleteSaved(_ macro: SavedMacro) {
        savedMacros.removeAll { $0.id == macro.id }
        persist()
        status = "Projektet togs bort."
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(savedMacros) else { return }
        UserDefaults.standard.set(data, forKey: "DunkAssist.savedMacros.v1")
    }

    private func arrangeLegacyScriptsIfNeeded() {
        guard scripts.count > 1, scripts.allSatisfy({ $0.canvasX == 24 && $0.canvasY == 24 }) else { return }
        for index in scripts.indices {
            scripts[index].canvasX = 24 + Double(index % 3) * 760
            scripts[index].canvasY = 24 + Double(index / 3) * 700
        }
    }

    func addScript(trigger: MacroTriggerKind) {
        recordUndo()
        let number = scripts.count + 1
        let value = trigger == .hotkey ? "Ctrl+Shift+\(min(number, 9))" : (trigger == .message ? "Klart" : "")
        let script = MacroScript(name: "Skript \(number)", trigger: trigger, triggerValue: value,
                                 canvasX: 24 + Double((number - 1) % 3) * 760,
                                 canvasY: 24 + Double((number - 1) / 3) * 700)
        scripts.append(script)
        selectedScriptID = script.id
        selectedBlockID = nil
        status = "Nytt startsript skapat."
    }

    func setScript(_ id: UUID, trigger: MacroTriggerKind? = nil, value: String? = nil, name: String? = nil) {
        recordUndo()
        guard let index = scripts.firstIndex(where: { $0.id == id }) else { return }
        if let trigger { scripts[index].trigger = trigger }
        if let value { scripts[index].triggerValue = value }
        if let name { scripts[index].name = name }
    }

    func setScriptPosition(_ id: UUID, x: Double, y: Double) {
        guard let index = scripts.firstIndex(where: { $0.id == id }) else { return }
        scripts[index].canvasX = max(12, x)
        scripts[index].canvasY = max(12, y)
    }

    func addElif(_ id: UUID) {
        guard block(id: id)?.kind == .ifMatch else { status = "ELIF behöver ett Om-block."; return }
        updateBlock(id) { $0.elifBranches.append(MacroBranch()) }
        status = "ELIF-villkor tillagt."
    }

    func removeScript(_ id: UUID) {
        guard scripts.count > 1, scripts.contains(where: { $0.id == id }) else { status = "Minst ett startsript måste finnas kvar."; return }
        recordUndo()
        scripts.removeAll { $0.id == id }
        selectedScriptID = scripts.first?.id
        selectedBlockID = nil
    }

    func selectScript(_ id: UUID) { selectedScriptID = id; selectedBlockID = nil }

    func toggleSelection(_ id: UUID) {
        selectedBlockID = id
        selectedScriptID = scriptContaining(id)?.id
        if selectedBlockIDs.contains(id) { selectedBlockIDs.remove(id) }
        else { selectedBlockIDs.insert(id) }
    }

    func selectBlock(_ id: UUID) { selectedBlockID = id; selectedScriptID = scriptContaining(id)?.id }

    func block(id: UUID) -> MacroBlock? {
        for script in scripts {
            if let found = find(id, in: script.blocks) { return found }
        }
        return nil
    }

    func updateBlock(_ id: UUID, _ update: (inout MacroBlock) -> Void) {
        guard block(id: id) != nil else { return }
        recordUndo()
        for scriptIndex in scripts.indices where self.update(id, in: &scripts[scriptIndex].blocks, with: update) { break }
    }

    func updateValue(_ id: UUID, key: String, value: String) {
        updateBlock(id) { block in
            block.values[key] = value
            switch key {
            case "region": block.regionName = value; block.values["regionID"] = ""
            case "count": block.repeats = Int(value) ?? block.repeats
            case "amount": block.seconds = Double(value) ?? block.seconds
            case "x": block.x = Double(value) ?? block.x
            case "y": block.y = Double(value) ?? block.y
            case "key": block.key = value
            case "mouseButton": block.mouseButton = value
            default: break
            }
        }
    }

    func toggleForever(_ id: UUID, value: Bool) { updateBlock(id) { $0.repeatsForever = value } }
    func toggleHoldUntilRelease(_ id: UUID, value: Bool) { updateBlock(id) { $0.holdUntilRelease = value } }

    func selectInspectorBlock(_ id: UUID?) { selectedBlockID = id }

    func insertDrop(_ items: [String], target: MacroDropTarget) -> Bool {
        var insertedAny = false
        for payload in items {
            if payload.hasPrefix("palette:") {
                let raw = String(payload.dropFirst("palette:".count))
                guard let kind = MacroBlockKind(rawValue: raw) else { continue }
                if kind.isEventToken {
                    switch kind {
                    case .eventStart: addScript(trigger: .startButton)
                    case .eventHotkey: addScript(trigger: .hotkey)
                    case .eventMessage: addScript(trigger: .message)
                    default: break
                    }
                    insertedAny = true
                    continue
                }
                if kind == .elifCondition {
                    let ownerID: UUID?
                    switch target {
                    case .input(let id, _): ownerID = id
                    case .list(.root(let scriptID), _):
                        ownerID = selectedBlockID.flatMap { scriptContaining($0)?.id == scriptID ? $0 : nil }
                    case .list(.children(let id), _), .list(.elseChildren(let id), _), .list(.elifBranch(let id, _), _): ownerID = id
                    }
                    if let ownerID, block(id: ownerID)?.kind == .ifMatch { addElif(ownerID); insertedAny = true }
                    else { status = "Släpp ELIF-blocket på ett Om-block." }
                    continue
                }
                var node = MacroBlock(kind: kind)
                if [.click, .clickLeft, .clickRight, .drag, .move, .keyPress, .keyHold, .keyRelease].contains(kind) {
                    node.values["afterDelay"] = standardActionDelay
                    node.values["afterDelayUnit"] = standardActionDelayUnit
                }
                if insertNew(node, target: target) { insertedAny = true }
            } else if payload.hasPrefix("node:"), let id = UUID(uuidString: String(payload.dropFirst("node:".count))) {
                if moveBlock(id, to: target) { insertedAny = true }
            }
        }
        return insertedAny
    }

    private func insertNew(_ node: MacroBlock, target: MacroDropTarget) -> Bool {
        guard canAccept(node, target: target) else { return false }
        recordUndo()
        insert(node, target: target)
        selectedScriptID = scriptContaining(target)?.id
        selectedBlockID = node.id
        return true
    }

    @discardableResult
    private func moveBlock(_ id: UUID, to target: MacroDropTarget) -> Bool {
        guard let original = block(id: id), canAccept(original, target: target) else { return false }
        let sourceLocation = location(of: id)
        if case .input(let ownerID, let slot) = target, original.id == block(id: ownerID)?.inputs[slot]?.id { return true }
        let targetOwner: UUID? = {
            switch target {
            case .list(.root(_), _): nil
            case .list(.children(let id), _), .list(.elseChildren(let id), _), .input(let id, _): id
            case .list(.elifBranch(let id, _), _): id
            }
        }()
        if let targetOwner, original.contains(id: targetOwner) { status = "Ett block kan inte flyttas in i sig självt."; return false }
        recordUndo()
        guard let extracted = takeBlock(id) else { return false }
        var adjusted = target
        if case .list(let destination, let targetIndex) = target,
           case .list(let source, let sourceIndex) = sourceLocation,
           source == destination, sourceIndex < targetIndex {
            adjusted = .list(destination, targetIndex - 1)
        }
        insert(extracted, target: adjusted)
        selectedBlockID = id
        selectedScriptID = scriptContaining(id)?.id
        return true
    }

    private func canAccept(_ node: MacroBlock, target: MacroDropTarget) -> Bool {
        guard !node.kind.isEventToken else { return false }
        switch target {
        case .input:
            return node.kind.isExpression
        case .list:
            return !node.kind.isExpression
        }
    }

    private func insert(_ node: MacroBlock, target: MacroDropTarget) {
        switch target {
        case .list(.root(let scriptID), let index):
            guard let scriptIndex = scripts.firstIndex(where: { $0.id == scriptID }) else { return }
            scripts[scriptIndex].blocks.insert(node, at: min(max(0, index), scripts[scriptIndex].blocks.count))
        case .list(.children(let ownerID), let index):
            _ = update(ownerID, in: &scripts, with: { owner in
                owner.children.insert(node, at: min(max(0, index), owner.children.count))
            })
        case .list(.elseChildren(let ownerID), let index):
            _ = update(ownerID, in: &scripts, with: { owner in
                if owner.kind == .ifMatch {
                    if let branchIndex = owner.elseChildren.firstIndex(where: { $0.kind == .elseBranch }) {
                        owner.elseChildren[branchIndex].children.insert(node, at: min(max(0, index), owner.elseChildren[branchIndex].children.count))
                    } else {
                        var branch = MacroBlock(kind: .elseBranch)
                        branch.children.append(node)
                        owner.elseChildren.append(branch)
                    }
                } else {
                    owner.elseChildren.insert(node, at: min(max(0, index), owner.elseChildren.count))
                }
            })
        case .list(.elifBranch(let ownerID, let branchID), let index):
            _ = update(ownerID, in: &scripts, with: { owner in
                guard let branchIndex = owner.elifBranches.firstIndex(where: { $0.id == branchID }) else { return }
                owner.elifBranches[branchIndex].blocks.insert(node, at: min(max(0, index), owner.elifBranches[branchIndex].blocks.count))
            })
        case .input(let ownerID, let slot):
            _ = update(ownerID, in: &scripts, with: { $0.inputs[slot] = node })
        }
    }

    private func scriptContaining(_ target: MacroDropTarget) -> MacroScript? {
        switch target {
        case .list(.root(let id), _): scripts.first(where: { $0.id == id })
        case .list(.children(let id), _), .list(.elseChildren(let id), _), .input(let id, _), .list(.elifBranch(let id, _), _): scriptContaining(id)
        }
    }

    private func scriptContaining(_ id: UUID) -> MacroScript? { scripts.first(where: { find(id, in: $0.blocks) != nil }) }

    private func find(_ id: UUID, in blocks: [MacroBlock]) -> MacroBlock? {
        for block in blocks {
            if block.id == id { return block }
            for child in block.inputs.values { if let result = find(id, in: [child]) { return result } }
            if let result = find(id, in: block.children) ?? find(id, in: block.elseChildren) { return result }
            for branch in block.elifBranches {
                if let condition = branch.condition, condition.id == id { return condition }
                if let result = find(id, in: branch.blocks) { return result }
            }
        }
        return nil
    }

    @discardableResult
    private func update(_ id: UUID, in scripts: inout [MacroScript], with change: (inout MacroBlock) -> Void) -> Bool {
        for scriptIndex in scripts.indices {
            if update(id, in: &scripts[scriptIndex].blocks, with: change) { return true }
        }
        return false
    }

    @discardableResult
    private func update(_ id: UUID, in blocks: inout [MacroBlock], with change: (inout MacroBlock) -> Void) -> Bool {
        for index in blocks.indices {
            if blocks[index].id == id { change(&blocks[index]); return true }
            for key in Array(blocks[index].inputs.keys) {
                if var child = blocks[index].inputs[key], update(id, in: &child, with: change) { blocks[index].inputs[key] = child; return true }
            }
            if update(id, in: &blocks[index].children, with: change) || update(id, in: &blocks[index].elseChildren, with: change) { return true }
            for branchIndex in blocks[index].elifBranches.indices {
                if var condition = blocks[index].elifBranches[branchIndex].condition, update(id, in: &condition, with: change) {
                    blocks[index].elifBranches[branchIndex].condition = condition; return true
                }
                if update(id, in: &blocks[index].elifBranches[branchIndex].blocks, with: change) { return true }
            }
        }
        return false
    }

    @discardableResult
    private func update(_ id: UUID, in block: inout MacroBlock, with change: (inout MacroBlock) -> Void) -> Bool {
        if block.id == id { change(&block); return true }
        for key in Array(block.inputs.keys) {
            if var child = block.inputs[key], update(id, in: &child, with: change) { block.inputs[key] = child; return true }
        }
        if update(id, in: &block.children, with: change) || update(id, in: &block.elseChildren, with: change) { return true }
        for branchIndex in block.elifBranches.indices {
            if var condition = block.elifBranches[branchIndex].condition, update(id, in: &condition, with: change) {
                block.elifBranches[branchIndex].condition = condition; return true
            }
            if update(id, in: &block.elifBranches[branchIndex].blocks, with: change) { return true }
        }
        return false
    }

    private func takeBlock(_ id: UUID) -> MacroBlock? {
        for scriptIndex in scripts.indices {
            if let node = take(id, from: &scripts[scriptIndex].blocks) { return node }
        }
        return nil
    }

    private func take(_ id: UUID, from blocks: inout [MacroBlock]) -> MacroBlock? {
        for index in blocks.indices {
            if blocks[index].id == id { return blocks.remove(at: index) }
            for key in Array(blocks[index].inputs.keys) {
                if let child = blocks[index].inputs[key], child.id == id { blocks[index].inputs[key] = nil; return child }
                if var child = blocks[index].inputs[key], let result = take(id, from: &child) { blocks[index].inputs[key] = child; return result }
            }
            if let result = take(id, from: &blocks[index].children) ?? take(id, from: &blocks[index].elseChildren) { return result }
            for branchIndex in blocks[index].elifBranches.indices {
                if blocks[index].elifBranches[branchIndex].condition?.id == id {
                    let result = blocks[index].elifBranches[branchIndex].condition
                    blocks[index].elifBranches[branchIndex].condition = nil
                    return result
                }
                if var condition = blocks[index].elifBranches[branchIndex].condition, let result = take(id, from: &condition) {
                    blocks[index].elifBranches[branchIndex].condition = condition; return result
                }
                if let result = take(id, from: &blocks[index].elifBranches[branchIndex].blocks) { return result }
            }
        }
        return nil
    }

    private func take(_ id: UUID, from block: inout MacroBlock) -> MacroBlock? {
        for key in Array(block.inputs.keys) {
            if let child = block.inputs[key], child.id == id { block.inputs[key] = nil; return child }
            if var child = block.inputs[key], let result = take(id, from: &child) { block.inputs[key] = child; return result }
        }
        if let result = take(id, from: &block.children) ?? take(id, from: &block.elseChildren) { return result }
        for branchIndex in block.elifBranches.indices {
            if block.elifBranches[branchIndex].condition?.id == id {
                let result = block.elifBranches[branchIndex].condition
                block.elifBranches[branchIndex].condition = nil
                return result
            }
            if var condition = block.elifBranches[branchIndex].condition, let result = take(id, from: &condition) {
                block.elifBranches[branchIndex].condition = condition; return result
            }
            if let result = take(id, from: &block.elifBranches[branchIndex].blocks) { return result }
        }
        return nil
    }

    func duplicateBlock(_ id: UUID) {
        guard let original = block(id: id), let location = location(of: id) else { return }
        let copy = original.deepCopy()
        switch location {
        case .list(.root(let scriptID), let index): _ = insertNew(copy, target: .list(.root(scriptID), index + 1))
        case .list(.children(let owner), let index): _ = insertNew(copy, target: .list(.children(owner), index + 1))
        case .list(.elseChildren(let owner), let index): _ = insertNew(copy, target: .list(.elseChildren(owner), index + 1))
        case .list(.elifBranch(let owner, let branch), let index): _ = insertNew(copy, target: .list(.elifBranch(owner, branch), index + 1))
        case .input(let owner, let slot): _ = insertNew(copy, target: .input(owner, slot))
        }
    }

    func deleteBlock(_ id: UUID) {
        guard block(id: id) != nil else { return }
        recordUndo()
        for scriptIndex in scripts.indices { _ = remove(id, from: &scripts[scriptIndex].blocks) }
        selectedBlockIDs.remove(id)
        if selectedBlockID == id { selectedBlockID = nil }
    }

    func deleteSelection() { if let selectedBlockID { deleteBlock(selectedBlockID) } }

    private func remove(_ id: UUID, from blocks: inout [MacroBlock]) -> Bool {
        if let index = blocks.firstIndex(where: { $0.id == id }) { blocks.remove(at: index); return true }
        for index in blocks.indices {
            for key in Array(blocks[index].inputs.keys) {
                if blocks[index].inputs[key]?.id == id { blocks[index].inputs[key] = nil; return true }
                if var child = blocks[index].inputs[key], remove(id, from: &child) { blocks[index].inputs[key] = child; return true }
            }
            if remove(id, from: &blocks[index].children) || remove(id, from: &blocks[index].elseChildren) { return true }
            for branchIndex in blocks[index].elifBranches.indices {
                if blocks[index].elifBranches[branchIndex].condition?.id == id { blocks[index].elifBranches[branchIndex].condition = nil; return true }
                if remove(id, from: &blocks[index].elifBranches[branchIndex].blocks) { return true }
            }
        }
        return false
    }

    private func remove(_ id: UUID, from block: inout MacroBlock) -> Bool {
        for key in Array(block.inputs.keys) {
            if block.inputs[key]?.id == id { block.inputs[key] = nil; return true }
            if var child = block.inputs[key], remove(id, from: &child) { block.inputs[key] = child; return true }
        }
        if remove(id, from: &block.children) || remove(id, from: &block.elseChildren) { return true }
        for branchIndex in block.elifBranches.indices {
            if block.elifBranches[branchIndex].condition?.id == id { block.elifBranches[branchIndex].condition = nil; return true }
            if var condition = block.elifBranches[branchIndex].condition, remove(id, from: &condition) {
                block.elifBranches[branchIndex].condition = condition; return true
            }
            if remove(id, from: &block.elifBranches[branchIndex].blocks) { return true }
        }
        return false
    }

    private func location(of id: UUID) -> MacroDropTarget? {
        for script in scripts {
            if let index = script.blocks.firstIndex(where: { $0.id == id }) { return .list(.root(script.id), index) }
            if let result = location(of: id, in: script.blocks) { return result }
        }
        return nil
    }

    private func location(of id: UUID, in blocks: [MacroBlock]) -> MacroDropTarget? {
        for owner in blocks {
            if let index = owner.children.firstIndex(where: { $0.id == id }) { return .list(.children(owner.id), index) }
            if let index = owner.elseChildren.firstIndex(where: { $0.id == id }) { return .list(.elseChildren(owner.id), index) }
            for (slot, input) in owner.inputs where input.id == id { return .input(owner.id, slot) }
            if let result = location(of: id, in: Array(owner.inputs.values)) ?? location(of: id, in: owner.children) ?? location(of: id, in: owner.elseChildren) { return result }
            for branch in owner.elifBranches {
                if let condition = branch.condition, condition.id == id { return .input(owner.id, "elif-\(branch.id.uuidString)") }
                if let index = branch.blocks.firstIndex(where: { $0.id == id }) { return .list(.elifBranch(owner.id, branch.id), index) }
                if let result = location(of: id, in: branch.blocks) { return result }
            }
        }
        return nil
    }

    func createFunctionFromSelection() {
        guard let script = selectedScript else { status = "Välj ett startsript först."; return }
        let blocks = selectedTopLevelBlocks(in: script.blocks)
        guard !blocks.isEmpty else { status = "Markera minst ett block i arbetsytan."; return }
        let cleanName = functionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { status = "Ange ett namn på blockgruppen."; return }
        recordUndo()
        functions.append(MacroFunction(name: cleanName, blocks: blocks.map { $0.deepCopy() }))
        functionName = "Mitt block \(functions.count + 1)"
        status = "Återanvändbart block sparat."
    }

    private func selectedTopLevelBlocks(in blocks: [MacroBlock]) -> [MacroBlock] {
        var result: [MacroBlock] = []
        for block in blocks {
            if selectedBlockIDs.contains(block.id) { result.append(block); continue }
            result += selectedTopLevelBlocks(in: Array(block.inputs.values))
            result += selectedTopLevelBlocks(in: block.children)
            result += selectedTopLevelBlocks(in: block.elseChildren)
            for branch in block.elifBranches { result += selectedTopLevelBlocks(in: branch.blocks) }
        }
        return result
    }

    func removeFunction(_ id: UUID) {
        recordUndo(); functions.removeAll { $0.id == id }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(snapshot())
        restore(previous); status = "Ångrade senaste ändringen."
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(snapshot())
        restore(next); status = "Gjorde om ändringen."
    }

    private func recordUndo() {
        undoStack.append(snapshot())
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    private func snapshot() -> MacroEditorSnapshot { MacroEditorSnapshot(name: name, scripts: scripts, functions: functions) }
    private func restore(_ snapshot: MacroEditorSnapshot) {
        name = snapshot.name; scripts = snapshot.scripts; functions = snapshot.functions
        if !scripts.contains(where: { $0.id == selectedScriptID }) { selectedScriptID = scripts.first?.id }
        if let selectedBlockID, block(id: selectedBlockID) == nil { self.selectedBlockID = nil }
    }
}

private extension MacroBlock {
    func contains(id target: UUID) -> Bool {
        if id == target { return true }
        return inputs.values.contains(where: { $0.contains(id: target) })
            || children.contains(where: { $0.contains(id: target) })
            || elseChildren.contains(where: { $0.contains(id: target) })
            || elifBranches.contains(where: { $0.condition?.contains(id: target) == true || $0.blocks.contains(where: { $0.contains(id: target) }) })
    }
}

// MARK: - Scratch-style macro editor UI

struct MacroBuilderView: View {
    @ObservedObject var store: MacroEditorStore
    @ObservedObject var runner: MacroRunner
    var regionOptions: [MacroRegionOption]
    var onRun: () -> Void
    var onPickCoordinate: (UUID) -> Void
    var onScan: (MacroBlock) -> Bool
    @State private var localKeyMonitor: Any?
    @State private var wheelMonitor: Any?
    @State private var panMonitor: Any?
    @State private var pointerInCanvas = false
    @State private var isPanningWorkspace = false
    @State private var lastPanPoint: NSPoint?
    @State private var workspaceZoom: CGFloat = 1
    @State private var workspacePan: CGSize = .zero
    @State private var inspectorWidth: CGFloat = 290
    @State private var dividerStartWidth: CGFloat?
    @State private var scriptDragOffsets: [UUID: CGSize] = [:]
    @State private var showLog = false

    var body: some View {
        HStack(spacing: 0) {
            palette.frame(width: 210)
            Divider()
            workspace.frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle().fill(Color.primary.opacity(0.12)).frame(width: 5).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 1).onChanged { value in
                    let start = dividerStartWidth ?? inspectorWidth
                    dividerStartWidth = start
                    inspectorWidth = min(480, max(220, start - value.translation.width))
                }.onEnded { _ in dividerStartWidth = nil })
                .help("Dra för att ändra kodvyns och inställningarnas bredd")
            inspector.frame(width: inspectorWidth)
        }
        .onAppear(perform: installEditorKeys)
        .onDisappear(perform: removeEditorKeys)
    }

    private var palette: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BLOCK").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(MacroCategory.allCases) { category in
                        DisclosureGroup(category.rawValue) {
                            VStack(spacing: 5) {
                                ForEach(MacroBlockKind.allCases.filter { $0.category == category }) { kind in
                                    Label(kind.rawValue, systemImage: kind.symbol)
                                        .font(.caption)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 8).padding(.vertical, 6)
                                        .background(blockColor(kind).opacity(0.15), in: RoundedRectangle(cornerRadius: 7))
                                        .contentShape(RoundedRectangle(cornerRadius: 7))
                                        .onTapGesture {
                                        if let scriptID = store.selectedScriptID,
                                           let index = store.selectedScript?.blocks.count {
                                            _ = store.insertDrop(["palette:\(kind.rawValue)"], target: .list(.root(scriptID), index))
                                        }
                                        }
                                    .draggable("palette:\(kind.rawValue)")
                                    .help("Dra blocket till arbetsytan")
                                }
                            }
                            .padding(.leading, 5).padding(.top, 5)
                        }
                        .font(.callout.weight(.semibold))
                    }
                }
            }
            Text("Dra uttrycksblock till de runda villkorsfacken. Dra kommandon in i loopar och villkor.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(12)
    }

    private var workspace: some View {
        VStack(spacing: 0) {
            workspaceHeader
            workspaceToolbar
            workspaceCanvas
            if showLog { executionLog }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var workspaceHeader: some View {
        HStack(spacing: 8) {
                TextField("Projektnamn", text: $store.name).textFieldStyle(.roundedBorder).frame(maxWidth: 230)
                Button("Spara") { store.save() }
                Menu("Öppna") {
                    ForEach(store.savedMacros) { macro in
                        Button(macro.name) { store.open(macro) }
                    }
                    if !store.savedMacros.isEmpty {
                        Divider()
                        ForEach(store.savedMacros) { macro in
                            Button("Ta bort \(macro.name)", role: .destructive) { store.deleteSaved(macro) }
                        }
                    }
                }
                Menu {
                    Button("När makrot startas") { store.addScript(trigger: .startButton) }
                    Button("När tangent trycks ned") { store.addScript(trigger: .hotkey) }
                    Button("När meddelande tas emot") { store.addScript(trigger: .message) }
                } label: { Label("Nytt startsript", systemImage: "plus") }
                Spacer(minLength: 2)
                Label(runner.status, systemImage: runner.isRunning ? "gearshape.2" : "checkmark.circle")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        .padding(10)
    }

    private var workspaceToolbar: some View {
        HStack(spacing: 7) {
                Button { onRun() } label: { Label("Kör", systemImage: "play.fill") }
                    .buttonStyle(.borderedProminent).disabled(runner.isArmed)
                Button { runner.pauseOrResume() } label: { Label(runner.isPaused ? "Fortsätt" : "Pausa", systemImage: "pause.fill") }
                    .disabled(!runner.isArmed)
                Button { runner.stop() } label: { Label("Stoppa", systemImage: "stop.fill") }
                    .disabled(!runner.isArmed)
                Divider().frame(height: 20)
                Button { store.undo() } label: { Image(systemName: "arrow.uturn.backward") }.help("Ångra (⌘Z)")
                Button { store.redo() } label: { Image(systemName: "arrow.uturn.forward") }.help("Gör om (⌘⇧Z)")
                Button(role: .destructive) { store.deleteSelection() } label: { Image(systemName: "trash") }.help("Ta bort markerat block (Delete)")
                Divider().frame(height: 20)
                Button { workspaceZoom = max(0.5, workspaceZoom - 0.1) } label: { Image(systemName: "minus.magnifyingglass") }.help("Zooma ut")
                Text("\(Int(workspaceZoom * 100))%")
                    .font(.caption.monospacedDigit()).frame(minWidth: 38)
                Button { workspaceZoom = min(2.5, workspaceZoom + 0.1) } label: { Image(systemName: "plus.magnifyingglass") }.help("Zooma in")
                Toggle("Logg", isOn: $runner.loggingEnabled).toggleStyle(.checkbox).font(.caption)
                    .onChange(of: runner.loggingEnabled) { _, enabled in if enabled { showLog = true } }
                Button { showLog.toggle() } label: { Image(systemName: showLog ? "text.alignleft" : "text.alignleft") }.help("Visa eller dölj körloggen")
                Spacer()
                Text("Ctrl+Shift+P paus · Ctrl+Shift+S stoppar")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        .padding(.horizontal, 10).padding(.bottom, 10)
    }

    private var workspaceCanvas: some View {
        GeometryReader { viewport in
                ZStack {
                    MacroEditorGrid()
                    ScrollView([.horizontal, .vertical]) {
                        ZStack(alignment: .topLeading) {
                            ForEach(store.scripts) { script in
                                scriptCanvas(script)
                                    .frame(width: 720, alignment: .topLeading)
                                    .offset(x: script.canvasX + (scriptDragOffsets[script.id]?.width ?? 0),
                                            y: script.canvasY + (scriptDragOffsets[script.id]?.height ?? 0))
                            }
                            HStack {
                                Image(systemName: "plus.circle.fill").foregroundStyle(.green)
                                Text("Flytta startsaker fritt · släpp ett händelseblock här för nytt startsript")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(width: 560, height: 44, alignment: .leading)
                            .padding(.horizontal, 12)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
                            .dropDestination(for: String.self) { items, _ in
                                store.insertDrop(items, target: .list(.root(store.selectedScriptID ?? UUID()), 0))
                            }
                            .offset(x: 900, y: 20)
                        }
                        .frame(width: max(viewport.size.width, 2400), height: max(viewport.size.height, 1800), alignment: .topLeading)
                        .padding(14)
                        .scaleEffect(workspaceZoom, anchor: .topLeading)
                        .frame(
                            width: max(viewport.size.width, 2400) * workspaceZoom,
                            height: max(viewport.size.height, 1800) * workspaceZoom,
                            alignment: .topLeading
                        )
                        .offset(workspacePan)
                    }
                }
                .onContinuousHover { phase in
                    switch phase {
                    case .active: pointerInCanvas = true
                    case .ended: pointerInCanvas = false
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomLeading) {
                Text(store.status).font(.caption).foregroundStyle(.secondary).padding(10)
        }
    }

    private var executionLog: some View {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("KÖRLOGG").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Spacer()
                        Button("Rensa") { runner.clearLog() }.font(.caption)
                        Button { showLog = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
                    }
                    if runner.loggingEnabled {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 3) {
                                ForEach(Array(runner.logLines.enumerated()), id: \.offset) { _, line in
                                    Text(line).font(.system(size: 11, design: .monospaced)).frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }.frame(height: 120)
                    } else {
                        Text("Loggning är avstängd.").font(.caption).foregroundStyle(.secondary).frame(height: 40, alignment: .leading)
                    }
                }
                .padding(10).background(Color(nsColor: .controlBackgroundColor))
    }

    private func scriptCanvas(_ script: MacroScript) -> some View {
        let triggerKind: MacroBlockKind = switch script.trigger {
        case .startButton: .eventStart
        case .hotkey: .eventHotkey
        case .message: .eventMessage
        }
        let container = MacroContainer.root(script.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "move.3d")
                    .foregroundStyle(.secondary)
                    .help("Dra för att placera startsaken fritt på arbetsytan")
                    .gesture(DragGesture(minimumDistance: 1).onChanged { value in
                        scriptDragOffsets[script.id] = value.translation
                    }.onEnded { value in
                        store.setScriptPosition(script.id, x: script.canvasX + value.translation.width, y: script.canvasY + value.translation.height)
                        scriptDragOffsets[script.id] = nil
                    })
                Button {
                    store.selectScript(script.id)
                    store.selectInspectorBlock(nil)
                } label: {
                    Label(triggerKind.rawValue, systemImage: triggerKind.symbol)
                        .font(.callout.weight(.bold)).foregroundStyle(.white)
                        .padding(9).background(Color.yellow.opacity(0.88), in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .draggable("palette:\(triggerKind.rawValue)")
                TextField("Skriptnamn", text: scriptNameBinding(script))
                    .textFieldStyle(.roundedBorder).frame(width: 130)
                Text(triggerDescription(script)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { store.removeScript(script.id) } label: { Image(systemName: "trash") }
                    .disabled(store.scripts.count < 2).help("Ta bort startsript")
            }
            .padding(8)
            .background(store.selectedScriptID == script.id && store.selectedBlockID == nil ? Color.yellow.opacity(0.12) : Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 10))
            .onTapGesture { store.selectScript(script.id) }

            ForEach(Array(script.blocks.enumerated()), id: \.element.id) { index, block in
                MacroDropGap(store: store, target: .list(container, index), label: "Släpp före")
                MacroBlockCard(block: block, store: store, runner: runner, location: .list(container, index), depth: 0)
            }
            MacroDropGap(store: store, target: .list(container, script.blocks.count), label: script.blocks.isEmpty ? "Dra block hit från paletten" : "Släpp efter")
        }
        .padding(10)
        .frame(maxWidth: 720, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.84), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(store.selectedScriptID == script.id ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: 1))
        .dropDestination(for: String.self) { items, _ in
            store.insertDrop(items, target: .list(container, script.blocks.count))
        }
    }

    private func triggerDescription(_ script: MacroScript) -> String {
        switch script.trigger {
        case .startButton: "Startas med Kör-knappen"
        case .hotkey: script.triggerValue
        case .message: "Meddelande: \(script.triggerValue)"
        }
    }

    private func scriptNameBinding(_ script: MacroScript) -> Binding<String> {
        Binding(get: { store.scripts.first(where: { $0.id == script.id })?.name ?? script.name }, set: { store.setScript(script.id, name: $0) })
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("INSTÄLLNINGAR").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            Divider()
            if let block = store.selectedBlock {
                Text(block.kind.rawValue).font(.headline)
                blockInspector(block)
            } else if let script = store.selectedScript {
                Text("Startskript").font(.headline)
                TextField("Namn", text: scriptNameBinding(script)).textFieldStyle(.roundedBorder)
                Picker("Starta när", selection: scriptTriggerBinding(script)) {
                    ForEach(MacroTriggerKind.allCases) { trigger in Text(trigger.rawValue).tag(trigger) }
                }
                if script.trigger != .startButton {
                    TextField(script.trigger == .hotkey ? "Kortkommando, t.ex. Ctrl+Shift+1" : "Meddelandets namn", text: scriptValueBinding(script))
                        .textFieldStyle(.roundedBorder)
                }
                Text("Varje startsript har en egen stapel block. Flera startsaker kan köras oberoende av varandra.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            Text("MINA BLOCK").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            TextField("Namn på grupp", text: $store.functionName).textFieldStyle(.roundedBorder)
            Button("Spara markerade som mitt block") { store.createFunctionFromSelection() }
                .disabled(store.selectedBlockIDs.isEmpty)
            if !store.functions.isEmpty {
                ForEach(store.functions) { function in
                    HStack {
                        Label(function.name, systemImage: "shippingbox")
                        Spacer()
                        Text("\(function.blocks.count)").foregroundStyle(.secondary)
                        Button(role: .destructive) { store.removeFunction(function.id) } label: { Image(systemName: "xmark") }
                    }.font(.caption)
                }
            }
            Divider().padding(.vertical, 4)
            Text("STANDARD FÖRDRÖJNING").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            Text("Nya mus- och tangentbordsblock får den här tiden efter varje åtgärd.")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                TextField("0", text: Binding(
                    get: { store.standardActionDelay },
                    set: { store.setStandardActionDelay($0) }
                ))
                .textFieldStyle(.roundedBorder).frame(width: 82)
                Picker("Enhet", selection: Binding(
                    get: { store.standardActionDelayUnit },
                    set: { store.setStandardActionDelayUnit($0) }
                )) {
                    Text("ms").tag("ms")
                    Text("s").tag("s")
                }
                .labelsHidden().frame(width: 76)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func blockInspector(_ block: MacroBlock) -> some View {
        switch block.kind {
        case .wait, .waitUntil:
            TextField("Tid", text: valueBinding(block, "amount", fallback: String(block.seconds))).textFieldStyle(.roundedBorder)
            Picker("Enhet", selection: valueBinding(block, "unit", fallback: "Sekunder")) {
                Text("ms").tag("Millisekunder")
                Text("s").tag("Sekunder")
                Text("min").tag("Minuter")
            }
            if block.kind == .waitUntil { Text("Dra ett villkorsblock till facket i arbetsytan.").font(.caption).foregroundStyle(.secondary) }
        case .repeatCount:
            TextField("Antal varv", text: valueBinding(block, "count", fallback: String(block.repeats))).textFieldStyle(.roundedBorder)
            Toggle("Upprepa för evigt", isOn: Binding(get: { store.block(id: block.id)?.repeatsForever ?? false }, set: { store.toggleForever(block.id, value: $0) }))
            Text("Det inre facket kan innehålla flera separata loopar.").font(.caption).foregroundStyle(.secondary)
        case .repeatUntil, .ifMatch:
            Text("Dra ett detektorblock eller ett uttryck som Och, Eller, Inte, Innehåller eller en jämförelse till villkorsfacket i arbetsytan.")
                .font(.caption).foregroundStyle(.secondary)
        case .repeatUntilKey:
            TextField("Tangent som avslutar", text: valueBinding(block, "key", fallback: "SPACE")).textFieldStyle(.roundedBorder)
            Text("Loopens inre block körs tills tangenten trycks. Sätt tangenten till OVERLAY för att avsluta med overlayknappen.")
                .font(.caption).foregroundStyle(.secondary)
        case .forever, .elseBranch, .stop:
            Text("Dra in kommandon i blockets inre fack.").font(.caption).foregroundStyle(.secondary)
        case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination:
            regionInspector(block)
        case .move, .drag:
            TextField("X (0–1 på vald skärm)", text: valueBinding(block, "x", fallback: String(block.x))).textFieldStyle(.roundedBorder)
            TextField("Y (0–1 på vald skärm)", text: valueBinding(block, "y", fallback: String(block.y))).textFieldStyle(.roundedBorder)
            Button("Välj musposition") { onPickCoordinate(block.id) }
            if block.kind == .drag { mouseButtonPicker(block) }
            actionDelayInspector(block)
        case .click, .clickLeft, .clickRight:
            mouseButtonPicker(block)
            repeatActionInspector(block)
            actionDelayInspector(block)
        case .keyPress, .keyHold, .keyRelease:
            TextField("Tangent", text: valueBinding(block, "key", fallback: block.key)).textFieldStyle(.roundedBorder)
            if block.kind == .keyHold {
                Toggle("Håll tills Släpp tangent", isOn: Binding(
                    get: { store.block(id: block.id)?.holdUntilRelease ?? false },
                    set: { store.toggleHoldUntilRelease(block.id, value: $0) }
                ))
                if !block.holdUntilRelease {
                    TextField("Hålltid i sekunder", text: valueBinding(block, "amount", fallback: String(block.seconds))).textFieldStyle(.roundedBorder)
                } else {
                    Text("Tangenten hålls nere tills ett Släpp tangent-block körs.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if block.kind == .keyPress { repeatActionInspector(block) }
            actionDelayInspector(block)
        case .setVariable, .changeVariable, .readVariable:
            TextField("Variabelnamn", text: valueBinding(block, "variable", fallback: "värde")).textFieldStyle(.roundedBorder)
            if block.kind != .readVariable {
                TextField("Värde / ändring", text: valueBinding(block, "value", fallback: block.kind == .setVariable ? "0" : "1")).textFieldStyle(.roundedBorder)
            } else {
                Text("Läsblocket ger variabelns aktuella värde till ett operatorfack.").font(.caption).foregroundStyle(.secondary)
            }
            if block.kind != .readVariable {
                Text("Dra ett siffervärde eller Läs variabel till värdefacket för att bygga uttryck.").font(.caption).foregroundStyle(.secondary)
            }
        case .contains, .equals, .greaterThan, .lessThan, .andCondition, .orCondition:
            TextField("Vänster värde", text: valueBinding(block, "leftText", fallback: "")).textFieldStyle(.roundedBorder)
            TextField("Höger värde", text: valueBinding(block, "rightText", fallback: "")).textFieldStyle(.roundedBorder)
            Text("Dra block till facken för att använda nästlade uttryck.").font(.caption).foregroundStyle(.secondary)
        case .notCondition:
            Text("Dra ett detektor- eller operatorblock till värdefacket i arbetsytan.").font(.caption).foregroundStyle(.secondary)
        case .textValue, .numberValue:
            TextField("Värde", text: valueBinding(block, "value", fallback: "")).textFieldStyle(.roundedBorder)
        case .sendMessage:
            TextField("Meddelande", text: valueBinding(block, "message", fallback: "Klart")).textFieldStyle(.roundedBorder)
        case .showNotification:
            TextField("Rubrik", text: valueBinding(block, "title", fallback: "DunkAssist")).textFieldStyle(.roundedBorder)
            TextField("Meddelande", text: valueBinding(block, "message", fallback: "Klart")).textFieldStyle(.roundedBorder)
        case .overlayButton:
            TextField("Knapptext", text: valueBinding(block, "title", fallback: "Klar")).textFieldStyle(.roundedBorder)
            Text("Visar en liten flytande knapp ovanpå andra appar. Knappen kan avsluta Upprepa tills tangent trycks när tangenten är OVERLAY.")
                .font(.caption).foregroundStyle(.secondary)
        case .playSound:
            Picker("Ljudkälla", selection: valueBinding(block, "source", fallback: "preset")) {
                Text("Förvalt ljud").tag("preset")
                Text("MP3-ljudfil").tag("file")
            }
            if (block.values["source"] ?? "preset") == "file" {
                Button("Välj MP3-fil…") {
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [.mp3]
                    panel.allowsMultipleSelection = false
                    if panel.runModal() == .OK, let url = panel.url { store.updateValue(block.id, key: "path", value: url.path) }
                }
                Text(block.values["path"]?.components(separatedBy: "/").last ?? "Ingen fil vald")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            } else {
                Picker("Ljud", selection: valueBinding(block, "soundName", fallback: "Glass")) {
                    ForEach(["Glass", "Hero", "Pop", "Purr", "Submarine", "Funk", "Ping", "Basso", "Blow", "Bottle", "Frog", "Morse", "Tink"], id: \.self) { Text($0).tag($0) }
                }
            }
        case .comment:
            TextEditor(text: valueBinding(block, "text", fallback: "Skriv en kommentar"))
                .frame(minHeight: 80).overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            Picker("Färg", selection: valueBinding(block, "color", fallback: "Gul")) {
                ForEach(["Gul", "Blå", "Grön", "Rosa", "Orange", "Vit"], id: \.self) { Text($0).tag($0) }
            }
            Stepper("Textstorlek: \(block.values["fontSize"] ?? "14") pt", value: Binding(
                get: { Int(block.values["fontSize"] ?? "14") ?? 14 },
                set: { store.updateValue(block.id, key: "fontSize", value: String(min(36, max(9, $0)))) }
            ), in: 9...36)
        case .callFunction:
            Picker("Mitt block", selection: valueBinding(block, "functionID", fallback: "")) {
                Text("Välj blockgrupp").tag("")
                ForEach(store.functions) { function in Text(function.name).tag(function.id.uuidString) }
            }
            .labelsHidden()
        case .eventStart, .eventHotkey, .eventMessage:
            EmptyView()
        case .elifCondition:
            Text("Använd ett Om-block och ett Annars-block för villkor.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func regionInspector(_ block: MacroBlock) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Sökruta", text: valueBinding(block, "region", fallback: block.regionName)).textFieldStyle(.roundedBorder)
            Menu("Välj sparad sökruta") {
                ForEach(regionOptions) { region in
                    Button(region.title) {
                        store.updateValue(block.id, key: "region", value: region.name)
                        store.updateValue(block.id, key: "regionID", value: region.id.uuidString)
                    }
                }
            }
            Button("Testa detektorblocket") {
                store.status = onScan(block) ? "Detektorträff i \(block.values["region"] ?? block.regionName)." : "Ingen träff från detektorblocket."
            }
            Text("Detektorblocket använder sökregeln som är sparad för rutan.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func mouseButtonPicker(_ block: MacroBlock) -> some View {
        Picker("Musknapp", selection: valueBinding(block, "mouseButton", fallback: block.mouseButton)) {
            Text("Vänster").tag("Vänster")
            Text("Höger").tag("Höger")
        }
    }

    private func actionDelayInspector(_ block: MacroBlock) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Delay efter action").font(.caption.weight(.semibold))
            HStack(spacing: 6) {
                TextField("0", text: valueBinding(block, "afterDelay", fallback: "0"))
                    .textFieldStyle(.roundedBorder).frame(width: 82)
                Picker("Enhet", selection: valueBinding(block, "afterDelayUnit", fallback: "ms")) {
                    Text("ms").tag("ms")
                    Text("s").tag("s")
                }
                .labelsHidden()
                .frame(width: 76)
            }
        }
        .padding(.top, 4)
    }

    private func valueBinding(_ block: MacroBlock, _ key: String, fallback: String) -> Binding<String> {
        Binding(
            get: { store.block(id: block.id)?.values[key] ?? fallback },
            set: { store.updateValue(block.id, key: key, value: $0) }
        )
    }

    private func scriptTriggerBinding(_ script: MacroScript) -> Binding<MacroTriggerKind> {
        Binding(get: { store.scripts.first(where: { $0.id == script.id })?.trigger ?? script.trigger }, set: { store.setScript(script.id, trigger: $0) })
    }

    private func scriptValueBinding(_ script: MacroScript) -> Binding<String> {
        Binding(get: { store.scripts.first(where: { $0.id == script.id })?.triggerValue ?? script.triggerValue }, set: { store.setScript(script.id, value: $0) })
    }

    private func installEditorKeys() {
        if localKeyMonitor == nil {
            localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if NSApp.keyWindow?.firstResponder is NSTextView { return event }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if flags.contains(.command), key == "z" {
                if flags.contains(.shift) { store.redo() } else { store.undo() }
                return nil
            }
            if (event.keyCode == 51 || event.keyCode == 117), store.selectedBlockID != nil {
                store.deleteSelection()
                return nil
            }
            return event
            }
        }
        guard wheelMonitor == nil else { return }
        wheelMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard pointerInCanvas else { return event }
            let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.004 : event.scrollingDeltaY * 0.055
            guard delta != 0 else { return nil }
            workspaceZoom = min(2.5, max(0.5, workspaceZoom + delta))
            return nil
        }
        guard panMonitor == nil else { return }
        panMonitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .rightMouseDragged, .rightMouseUp]) { event in
            switch event.type {
            case .rightMouseDown:
                guard pointerInCanvas else { return event }
                isPanningWorkspace = true
                lastPanPoint = event.locationInWindow
                return nil
            case .rightMouseDragged:
                guard isPanningWorkspace, let previousPoint = lastPanPoint else { return event }
                let currentPoint = event.locationInWindow
                workspacePan.width += currentPoint.x - previousPoint.x
                workspacePan.height -= currentPoint.y - previousPoint.y
                lastPanPoint = currentPoint
                return nil
            case .rightMouseUp:
                guard isPanningWorkspace else { return event }
                isPanningWorkspace = false
                lastPanPoint = nil
                return nil
            default:
                return event
            }
        }
    }

    private func repeatActionInspector(_ block: MacroBlock) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("UPPREPA ÅTGÄRD").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            TextField("Antal", text: valueBinding(block, "repeatTimes", fallback: "1")).textFieldStyle(.roundedBorder)
            HStack(spacing: 5) {
                Text("Paus mellan")
                TextField("0", text: valueBinding(block, "repeatDelay", fallback: "0")).textFieldStyle(.roundedBorder).frame(width: 64)
                Picker("Enhet", selection: valueBinding(block, "repeatDelayUnit", fallback: "ms")) {
                    Text("ms").tag("ms"); Text("s").tag("s")
                }.labelsHidden().frame(width: 62)
            }
        }
    }

    private func removeEditorKeys() {
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        if let wheelMonitor { NSEvent.removeMonitor(wheelMonitor) }
        if let panMonitor { NSEvent.removeMonitor(panMonitor) }
        localKeyMonitor = nil
        wheelMonitor = nil
        panMonitor = nil
        isPanningWorkspace = false
        lastPanPoint = nil
    }
}

private struct MacroBlockCard: View {
    let block: MacroBlock
    @ObservedObject var store: MacroEditorStore
    @ObservedObject var runner: MacroRunner
    let location: MacroDropTarget
    let depth: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Button { store.toggleSelection(block.id) } label: {
                    Image(systemName: store.selectedBlockIDs.contains(block.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(store.selectedBlockIDs.contains(block.id) ? Color.accentColor : Color.white.opacity(0.8))
                }.buttonStyle(.plain).help("Markera för att spara som eget block")
                Button { store.selectBlock(block.id) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: block.kind.symbol)
                        Text(block.kind.rawValue).font(.callout.weight(.semibold))
                        Text(blockSummary(block)).font(.caption).opacity(0.85).lineLimit(1)
                    }.foregroundStyle(.white)
                }.buttonStyle(.plain)
                Spacer(minLength: 4)
                Button { store.duplicateBlock(block.id) } label: { Image(systemName: "doc.on.doc") }.help("Kopiera block och nästlade block")
                Button(role: .destructive) { store.deleteBlock(block.id) } label: { Image(systemName: "trash") }.help("Ta bort block")
            }
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(blockColor(block.kind), in: RoundedRectangle(cornerRadius: 9))
            .draggable("node:\(block.id.uuidString)")
            .dropDestination(for: String.self) { items, location in
                let target: MacroDropTarget
                if case .list(let container, let index) = self.location {
                    target = .list(container, index + (location.y > 38 ? 1 : 0))
                } else { target = self.location }
                return store.insertDrop(items, target: target)
            }

            if block.kind == .comment {
                Text(block.values["text"] ?? "")
                    .font(.system(size: Double(block.values["fontSize"] ?? "14") ?? 14))
                    .foregroundStyle(commentColor(block.values["color"] ?? "Gul"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .textSelection(.enabled)
            }

            if !block.kind.inputSlots.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(block.kind.inputSlots, id: \.self) { slot in
                        HStack(spacing: 6) {
                            Text(slotTitle(slot)).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                            if let input = block.inputs[slot] {
                                nested(input, at: .input(block.id, slot), level: depth + 1)
                            } else {
                                MacroDropGap(store: store, target: .input(block.id, slot), label: "Dra villkor hit")
                                    .frame(maxWidth: 220)
                            }
                        }
                    }
                }.padding(.leading, 20)
            }

            if [.repeatCount, .repeatUntil, .repeatUntilKey, .forever, .ifMatch, .elseBranch].contains(block.kind) {
                if !block.children.isEmpty || [.repeatCount, .repeatUntil, .repeatUntilKey, .forever, .ifMatch, .elseBranch].contains(block.kind) {
                    blockList(block.children, owner: block.id, container: .children(block.id), label: "Dra block hit")
                }
                if block.kind == .ifMatch {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(block.elifBranches) { branch in
                            let slot = "elif:\(branch.id.uuidString)"
                            VStack(alignment: .leading, spacing: 5) {
                                Text("ELIF").font(.caption2.weight(.bold)).foregroundStyle(.orange)
                                if let condition = block.inputs[slot] {
                                    nested(condition, at: .input(block.id, slot), level: depth + 1)
                                } else {
                                    MacroDropGap(store: store, target: .input(block.id, slot), label: "Dra ELIF-villkor hit")
                                }
                                blockList(branch.blocks, owner: block.id, container: .elifBranch(block.id, branch.id), label: "Dra ELIF-block hit")
                            }
                            .padding(6).background(Color.orange.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
                        }
                        Button("+ ELIF") { store.addElif(block.id) }.font(.caption)
                        Text("ANNARS").font(.caption2.weight(.bold)).foregroundStyle(.secondary).padding(.leading, 5)
                        if let elseBlock = block.elseChildren.first(where: { $0.kind == .elseBranch }) {
                            blockList(elseBlock.children, owner: elseBlock.id, container: .children(elseBlock.id), label: "Dra block hit")
                        } else if !block.elseChildren.isEmpty {
                            blockList(block.elseChildren, owner: block.id, container: .elseChildren(block.id), label: "Dra block hit")
                        } else {
                            MacroDropGap(store: store, target: .list(.elseChildren(block.id), 0), label: "Släpp Annars-blocket eller dess innehåll här")
                        }
                    }
                    .padding(6).background(Color.orange.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(7)
        .padding(.leading, CGFloat(min(depth, 8)) * 12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(
            runner.activeBlockIDs.contains(block.id) ? Color.white : (runner.activeLoopIDs.contains(block.id) ? Color.purple : (store.selectedBlockID == block.id ? Color.accentColor : Color.primary.opacity(0.08))),
            lineWidth: runner.activeBlockIDs.contains(block.id) || runner.activeLoopIDs.contains(block.id) ? 3 : (store.selectedBlockID == block.id ? 2 : 1)
        ))
    }

    private func blockList(_ items: [MacroBlock], owner: UUID, container: MacroContainer, label: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, child in
                MacroDropGap(store: store, target: .list(container, index), label: "Släpp före")
                nested(child, at: .list(container, index), level: depth + 1)
            }
            MacroDropGap(store: store, target: .list(container, items.count), label: items.isEmpty ? label : "Släpp efter")
        }
        .padding(.leading, 14).padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 8))
    }

    private func nested(_ child: MacroBlock, at target: MacroDropTarget, level: Int) -> AnyView {
        AnyView(MacroBlockCard(block: child, store: store, runner: runner, location: target, depth: level))
    }

    private func slotTitle(_ slot: String) -> String {
        switch slot { case "condition": "VILLKOR"; case "left": "VÄNSTER"; case "right": "HÖGER"; default: slot.uppercased() }
    }
}

private struct MacroDropGap: View {
    @ObservedObject var store: MacroEditorStore
    let target: MacroDropTarget
    let label: String

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color.accentColor.opacity(0.035))
            .frame(minHeight: 22)
            .overlay {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle").font(.caption2)
                    Text(label).font(.caption2)
                }.foregroundStyle(.secondary)
            }
            .dropDestination(for: String.self) { items, _ in store.insertDrop(items, target: target) }
    }
}

private struct MacroEditorGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            stride(from: 0.0, through: size.width, by: 24).forEach { x in
                stride(from: 0.0, through: size.height, by: 24).forEach { y in
                    path.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4))
                }
            }
            context.fill(path, with: .color(.secondary.opacity(0.25)))
        }
        .background(Color(nsColor: .textBackgroundColor).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private func blockColor(_ kind: MacroBlockKind) -> Color {
    switch kind {
    case .move: return Color(red: 0.19, green: 0.48, blue: 0.88)
    case .click, .clickLeft: return Color(red: 0.14, green: 0.39, blue: 0.82)
    case .clickRight: return Color(red: 0.23, green: 0.34, blue: 0.73)
    case .drag: return Color(red: 0.27, green: 0.57, blue: 0.91)
    case .keyPress: return Color(red: 0.16, green: 0.58, blue: 0.84)
    case .keyHold: return Color(red: 0.09, green: 0.48, blue: 0.72)
    case .keyRelease: return Color(red: 0.22, green: 0.40, blue: 0.72)
    default: break
    }
    return switch kind.category {
    case .events: .yellow.opacity(0.88)
    case .control: .orange.opacity(0.92)
    case .detector: .green.opacity(0.84)
    case .mouse: .blue.opacity(0.86)
    case .keyboard: .blue.opacity(0.72)
    case .variables: .orange.opacity(0.76)
    case .operators: .green.opacity(0.74)
    case .myBlocks: .purple.opacity(0.85)
    case .sound: .pink.opacity(0.78)
    case .comments: .yellow.opacity(0.72)
    }
}

private func commentColor(_ name: String) -> Color {
    switch name {
    case "Blå": .cyan
    case "Grön": .green
    case "Rosa": .pink
    case "Orange": .orange
    case "Vit": .white
    default: .yellow
    }
}

private func blockSummary(_ block: MacroBlock) -> String {
    switch block.kind {
    case .scan, .scanText, .scanColor, .scanGender, .scanStar, .scanNumber, .scanCombination:
        return block.values["region"].flatMap { $0.isEmpty ? nil : $0 } ?? block.regionName
    case .wait: return "\(block.values["amount"] ?? "1") \(block.values["unit"] ?? "Sekunder")"
    case .repeatCount: return block.repeatsForever ? "∞" : "\(block.values["count"] ?? String(block.repeats)) varv"
    case .repeatUntilKey: return block.values["key"] ?? "SPACE"
    case .move, .drag: return "(\(block.values["x"] ?? "0.5"), \(block.values["y"] ?? "0.5"))"
    case .keyPress, .keyHold, .keyRelease: return block.values["key"] ?? block.key
    case .setVariable, .changeVariable, .readVariable: return block.values["variable"] ?? "värde"
    case .sendMessage: return block.values["message"] ?? "Klart"
    case .showNotification: return block.values["title"] ?? "DunkAssist"
    case .playSound: return block.values["source"] == "file" ? (block.values["path"]?.components(separatedBy: "/").last ?? "MP3") : (block.values["soundName"] ?? "Glass")
    case .comment: return block.values["text"] ?? ""
    case .overlayButton: return block.values["title"] ?? "Klar"
    default: return ""
    }
}
