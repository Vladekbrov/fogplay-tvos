import Foundation
import GameController
import FogPlayCore

/// Ввод с Siri Remote / внешнего геймпада (GCController) → wire-сообщения
/// `gamepad` (`cg/d.java` + `LogicalControl`).
///
/// GameController отдаёт значения опросом (аналог Android-цикла
/// `Choreographer`/`onInputEvent`), поэтому опрашиваем состояние 60 раз в
/// секунду и отправляем только изменения.
///
/// Класс намеренно **не** помечен `@MainActor`: `SessionController` держит его
/// свойством, сам не изолирован (его делегатные методы реализуют nonisolated
/// протокол `RemotePlaySessionDelegate`), а `@MainActor`-init вызывается из
/// неизованного контекста. Конфайнмент к главной очереди держится по
/// конструкции: `init`/`start`/`stop` зовутся с UI, `Timer` висит на
/// `RunLoop.main`, а всё, что трогает `@Published` или объекты GameController,
/// переводится на главную очередь через `onMain` — на очередь доставки
/// уведомлений `GCController` полагаться нельзя.
public final class GameControllerInput: ObservableObject {

    public weak var sender: GamepadSender?

    @Published public private(set) var isConnected: Bool = false
    @Published public private(set) var controllerDescription: String = "Siri Remote"

    private var controller: GCController?
    private var timer: Timer?
    private var lastSent: GamepadState?

    public init(sender: GamepadSender? = nil) {
        self.sender = sender
        NotificationCenter.default.addObserver(
            self, selector: #selector(controllerDidConnect(_:)),
            name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(controllerDidDisconnect(_:)),
            name: .GCControllerDidDisconnect, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        // Таймер висит на RunLoop.main, а invalidate() у run-loop таймера
        // разрешён только с той же очереди: deinit может прийти с любой.
        let timer = self.timer
        if Thread.isMainThread {
            timer?.invalidate()
        } else {
            DispatchQueue.main.async { timer?.invalidate() }
        }
    }

    // MARK: - Жизненный цикл

    public func start() {
        stop()
        refreshControllers()
        // completionHandler у startWirelessControllerDiscovery без параметров
        // и может прийти с фоновой очереди — на главную всё равно уводим.
        GCController.startWirelessControllerDiscovery { [weak self] in
            Task { @MainActor in
                self?.refreshControllers()
            }
        }

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        lastSent = nil
        // Иначе контроллер продолжает искать пары и жрёт батарею после
        // завершения стрима.
        GCController.stopWirelessControllerDiscovery()
    }

    // MARK: - Контроллеры

    /// Перечитывает список контроллеров. Уведомления GameController приходят
    /// не гарантированно с главной очереди, а здесь мутируется `@Published`.
    private func refreshControllers() {
        onMain { [weak self] in
            guard let self = self else { return }
            let controllers = GCController.controllers()
            self.controller = controllers.first { $0.extendedGamepad != nil } ?? controllers.first
            self.isConnected = self.controller != nil
            if let controller = self.controller {
                self.controllerDescription = controller.vendorName ?? "Контроллер"
            }
        }
    }

    private func onMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    @objc private func controllerDidConnect(_ note: Notification) {
        refreshControllers()
    }

    @objc private func controllerDidDisconnect(_ note: Notification) {
        // Отключившийся контроллер мог быть тем, что мы опрашивали: перечитываем
        // список, а не полагаемся на объект из уведомления.
        refreshControllers()
        onMain { [weak self] in
            guard let self = self else { return }
            if self.controller == nil {
                self.lastSent = nil
            }
        }
    }

    // MARK: - Опрос

    private func poll() {
        guard let controller = controller else { return }

        var next = GamepadState.neutral
        if let extended = controller.extendedGamepad {
            apply(extended: extended, to: &next)
        } else if let micro = controller.microGamepad {
            apply(micro: micro, to: &next)
        }

        if next != lastSent {
            lastSent = next
            sender?.sendGamepadState(next)
        }
    }

    // MARK: - Маппинг

    private func apply(micro pad: GCMicroGamepad, to state: inout GamepadState) {
        // Siri Remote: точка касания (аналоговый dpad) + A + X. Цифровые
        // кнопки dpad — для игр, которые читают именно кнопки.
        state.set(.dpadUp, pressed: pressed(pad.dpad.up))
        state.set(.dpadDown, pressed: pressed(pad.dpad.down))
        state.set(.dpadLeft, pressed: pressed(pad.dpad.left))
        state.set(.dpadRight, pressed: pressed(pad.dpad.right))
        state.set(.south, pressed: pressed(pad.buttonA))
        state.set(.east, pressed: pressed(pad.buttonX))
        // Точка касания пульта — ещё и аналоговый стик: игры читают левый
        // стик (leftX/leftY). Android-оси: -1 — вверх/влево, поэтому Y инвертируем.
        state.set(.leftX, value: Double(pad.dpad.xAxis.value))
        state.set(.leftY, value: Double(-pad.dpad.yAxis.value))
    }

    private func apply(extended pad: GCExtendedGamepad, to state: inout GamepadState) {
        state.set(.south, pressed: pressed(pad.buttonA))
        state.set(.east, pressed: pressed(pad.buttonB))
        state.set(.west, pressed: pressed(pad.buttonX))
        state.set(.north, pressed: pressed(pad.buttonY))
        state.set(.l1, pressed: pressed(pad.leftShoulder))
        state.set(.r1, pressed: pressed(pad.rightShoulder))
        state.set(.l2, pressed: pad.leftTrigger.value > 0.5)
        state.set(.r2, pressed: pad.rightTrigger.value > 0.5)
        state.set(.select, pressed: pressed(pad.buttonMenu))
        state.set(.start, pressed: pressed(pad.buttonOptions))
        state.set(.l3, pressed: pressed(pad.leftThumbstickButton))
        state.set(.r3, pressed: pressed(pad.rightThumbstickButton))

        state.set(.dpadUp, pressed: pressed(pad.dpad.up))
        state.set(.dpadDown, pressed: pressed(pad.dpad.down))
        state.set(.dpadLeft, pressed: pressed(pad.dpad.left))
        state.set(.dpadRight, pressed: pressed(pad.dpad.right))

        // Android-оси: -1 — вверх/влево (GameController: +1 — вверх), поэтому Y инвертируем.
        state.set(.leftX, value: Double(pad.leftThumbstick.xAxis.value))
        state.set(.leftY, value: Double(-pad.leftThumbstick.yAxis.value))
        state.set(.rightX, value: Double(pad.rightThumbstick.xAxis.value))
        state.set(.rightY, value: Double(-pad.rightThumbstick.yAxis.value))

        state.leftTrigger = Double(pad.leftTrigger.value)
        state.rightTrigger = Double(pad.rightTrigger.value)
    }

    private func pressed(_ input: GCControllerButtonInput?) -> Bool {
        (input?.value ?? 0) > 0.5
    }
}