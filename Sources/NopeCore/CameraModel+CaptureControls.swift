import Foundation

// The capture button's pickers (the Camera Control; new in 1.3): which pickers the camera's
// state asks for, how they follow it, and what a pick does. The types are in
// `CaptureControls.swift`.

extension CameraModel {
    /// The pickers the capture button should show now, from the person's choice of items
    /// (``CaptureControlsModel/items``) and the camera's state.
    ///
    /// The rules are those of the interface's own controls, so the button never offers what
    /// the screen doesn't:
    ///
    /// - Exposure compensation is offered on every lens that has it, in full auto too. It is
    ///   shown disabled while it can't change the exposure
    ///   (``ControlAvailability/blockedByManualExposure``).
    /// - ISO, shutter and aperture are offered only while manual controls are on
    ///   (``ManualControlsModel/isEnabled``) and the lens can set them. A fixed aperture has no
    ///   picker.
    /// - While manual controls are on, a control the person hid from the row
    ///   (``ManualControlsModel/isShown(_:)``) has no picker. In full auto, where there is no row,
    ///   exposure compensation keeps its own.
    /// - The lens is offered where the lens buttons show two lenses or more and the lens in use
    ///   is one of them (``CameraSwitch/lensGroup(lenses:selected:)``), and is disabled while the
    ///   lens can't be changed (``lensChangeBlocker``).
    /// - Each value picker's options are the control's steps on the lens in use
    ///   (``ManualControlsModel/scale(for:)``), and its selection is the step nearest to the
    ///   value in use.
    /// - Every picker is disabled while the camera isn't running, and while the person locked the
    ///   controls (``areControlsLocked``), so that a light press by accident changes nothing. They are
    ///   disabled, not removed: removing them reconfigures the capture session, also during a recording.
    ///
    /// - Returns: The pickers, in the order of `CaptureControlItem.allCases`. None without
    ///   labels (``CaptureControlsModel/labels``) or before the camera is ready.
    public func captureControlPickers() -> [CaptureControlPicker] {
        guard let labels = captureControls.labels, let capabilities, let lens = selectedLens else { return [] }
        let isUsable = sessionStatus.canCapture && !areControlsLocked
        return captureControls.items.compactMap { item in
            if let control = item.manualControl {
                return valuePicker(for: item, control: control, labels: labels, isUsable: isUsable)
            }
            return lensPicker(lenses: capabilities.lenses, selected: lens, labels: labels, isUsable: isUsable)
        }
    }

    /// The picker of a manual control, or `nil` where the control isn't offered.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - control: The item's manual control.
    ///   - labels: The app's words and symbols.
    ///   - isUsable: Whether the camera is running and the controls aren't locked.
    /// - Returns: The picker, or `nil`.
    private func valuePicker(
        for item: CaptureControlItem, control: ManualControl, labels: CaptureControlLabels, isUsable: Bool
    ) -> CaptureControlPicker? {
        guard let scale = manual.scale(for: control) else { return nil }
        let availability = manual.availability(of: control)
        if control != .exposureCompensation {
            guard manual.isEnabled, availability.isAdjustable else { return nil }
        }
        if manual.isEnabled, !manual.isShown(control) { return nil }
        let selected = manual.value(of: control).map(scale.nearestIndex(to:)) ?? 0
        return CaptureControlPicker(
            item: item, title: labels.title(item), symbolName: labels.symbolName(item),
            optionTitles: scale.values.map { labels.value(control, $0) }, selectedIndex: selected,
            isEnabled: isUsable && availability.isAdjustable)
    }

    /// The lens picker, or `nil` where the lens buttons offer no choice, or show lenses the one in
    /// use isn't among (the rear lenses, while the only front camera is in use): a picker always
    /// has a selection, and none of its options would be the lens in use.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses.
    ///   - selected: The lens in use.
    ///   - labels: The app's words and symbols.
    ///   - isUsable: Whether the camera is running and the controls aren't locked.
    /// - Returns: The picker, or `nil`.
    private func lensPicker(lenses: [Lens], selected: Lens, labels: CaptureControlLabels, isUsable: Bool)
        -> CaptureControlPicker?
    {
        let group = CameraSwitch.lensGroup(lenses: lenses, selected: selected)
        guard group.count > 1, let index = group.firstIndex(where: { $0.id == selected.id }) else { return nil }
        return CaptureControlPicker(
            item: .lens, title: labels.title(.lens), symbolName: labels.symbolName(.lens),
            optionTitles: group.map { labels.lens($0) }, selectedIndex: index, isEnabled: isUsable && canChangeLens)
    }

    /// The intent a pick stands for, or `nil` when the picker has no such option any more, as
    /// after a change of lens.
    ///
    /// - Parameter pick: The option the person chose.
    /// - Returns: The intent: a lens, exposure compensation (which works in full auto too), or
    ///   a manual control's value.
    func captureControlIntent(for pick: CaptureControlPick) -> CameraIntent? {
        guard let control = pick.item.manualControl else {
            let group = CameraSwitch.lensGroup(lenses: capabilities?.lenses ?? [], selected: selectedLens)
            return group.indices.contains(pick.index) ? .selectLens(group[pick.index].id) : nil
        }
        guard let values = manual.scale(for: control)?.values, values.indices.contains(pick.index) else { return nil }
        let value = values[pick.index]
        return control == .exposureCompensation ? .auto(.setExposureCompensation(value)) : .manual(.setValue(control, value))
    }

    /// Shows the capture button's pickers and keeps them in step with the camera until the task
    /// is cancelled. Interfaces run it in a `.task` while the camera screen is shown. Returns at
    /// once with a backend that has no such button (``CaptureControlsBackend``) or on a device
    /// without one; ``CaptureControlsModel/isSupported`` says which.
    ///
    /// Nothing polls: it waits for Observation's change notifications, and sends the backend
    /// only what changed. A change of lens, of the items or of manual controls replaces the
    /// pickers; a change of a value only moves a picker's selection.
    public func observeCaptureControls() async {
        guard let backend = backend as? any CaptureControlsBackend else { return }
        captureControls.isSupported = await backend.supportsCaptureControls()
        guard captureControls.isSupported else { return }
        let (changes, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        await showCaptureControls(trackedCaptureControlPickers(continuation), on: backend)
        for await _ in changes {
            await showCaptureControls(trackedCaptureControlPickers(continuation), on: backend)
        }
    }

    /// Reads the pickers the state asks for, and asks to hear of the next change of anything
    /// read.
    ///
    /// - Parameter continuation: Told at the next change.
    /// - Returns: The pickers.
    private func trackedCaptureControlPickers(_ continuation: AsyncStream<Void>.Continuation) -> [CaptureControlPicker] {
        withObservationTracking {
            captureControlPickers()
        } onChange: {
            continuation.yield()
        }
    }

    /// Sends the backend what differs between the pickers last sent and new ones.
    ///
    /// The pickers are recorded as sent before the backend is called, so a pick or a change
    /// that arrives during the call is compared with them and not with older ones.
    ///
    /// - Parameters:
    ///   - pickers: The pickers the state asks for now.
    ///   - backend: The backend.
    func showCaptureControls(_ pickers: [CaptureControlPicker], on backend: any CaptureControlsBackend) async {
        let change = CaptureControlsModel.change(from: captureControls.requested, to: pickers)
        captureControls.requested = pickers
        switch change {
        case .none:
            return
        case .replace:
            let taken = await backend.setCaptureControls(pickers)
            captureControls.shown = pickers.filter { taken.contains($0.item) }
        case .update(let changed):
            for picker in changed {
                await backend.updateCaptureControl(picker.item, selectedIndex: picker.selectedIndex, isEnabled: picker.isEnabled)
            }
            captureControls.shown = pickers.filter { picker in captureControls.shown.contains { $0.item == picker.item } }
        }
    }

    /// Performs each option the person chooses on the capture button until the backend's stream
    /// ends or the task is cancelled. Interfaces run it in a `.task` while the camera screen is
    /// shown, beside ``observeCaptureControls()``. Returns at once with a backend that has no
    /// such button.
    public func serveCaptureControlPicks() async {
        guard let backend = backend as? any CaptureControlsBackend else { return }
        for await pick in backend.captureControlPicks {
            await performCaptureControlPick(pick, on: backend)
        }
    }

    /// Performs one pick as the intent it stands for, then brings the picker in line with the
    /// camera, so a pick the camera refused goes back to the value in use.
    ///
    /// A pick of the option the picker already shows is ignored: the person changed nothing,
    /// and a picker whose selection the package itself moved (as an automatic ISO changes) must
    /// never count as the person's choice, which would switch the control to Manual.
    ///
    /// While the controls are locked (``areControlsLocked``) a pick changes nothing, whatever the
    /// button still reports: the picker goes back to the value in use.
    ///
    /// - Parameters:
    ///   - pick: The option chosen.
    ///   - backend: The backend.
    func performCaptureControlPick(_ pick: CaptureControlPick, on backend: any CaptureControlsBackend) async {
        guard let position = captureControls.requested.firstIndex(where: { $0.item == pick.item }),
            captureControls.requested[position].selectedIndex != pick.index,
            let intent = captureControlIntent(for: pick)
        else { return }
        captureControls.requested[position].selectedIndex = pick.index
        if !areControlsLocked { await send(intent) }
        await showCaptureControls(captureControlPickers(), on: backend)
    }
}
