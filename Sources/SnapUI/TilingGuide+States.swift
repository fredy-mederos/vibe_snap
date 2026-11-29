import SnapApplication

extension TilingGuide {
    /// The guide for the clashing settings as they are now, in the words System Settings uses: one group per
    /// section of Desktop & Dock, in Settings' order.
    @MainActor
    public static func make(states: [MacTilingState], wording: SystemSettingsWording) -> TilingGuide {
        let groups = MacSettingsSection.allCases.compactMap { section -> Group? in
            let items = states.filter { $0.option.section == section }
                .map { Item(option: $0.option, name: wording.name(of: $0.option), isOn: $0.isOn) }
            guard !items.isEmpty else { return nil }
            return Group(path: [wording.settingsAppName, wording.paneName, wording.name(of: section)], items: items)
        }
        return TilingGuide(groups: groups)
    }
}
