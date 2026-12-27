import CarPlay
import UIKit
import UI

@MainActor
final class CarPlayController {
    private let interfaceController: CPInterfaceController
    private let vm = RadioViewModel.shared

    private var tabBarTemplate: CPTabBarTemplate!
    private var radioListTemplate: CPListTemplate!
    private var presetsListTemplate: CPListTemplate!
    private var yearsListTemplate: CPListTemplate!

    init(interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        setup()
    }

    private func setup() {
        CPNowPlayingTemplate.shared.isAlbumArtistButtonEnabled = false
        CPNowPlayingTemplate.shared.isUpNextButtonEnabled = false

        radioListTemplate = CPListTemplate(title: "Radio", sections: makeRadioSections())
        radioListTemplate.tabTitle = "Radio"
        radioListTemplate.tabImage = UIImage(systemName: "radio")

        presetsListTemplate = CPListTemplate(title: "Presets", sections: makePresetsSections())
        presetsListTemplate.tabTitle = "Presets"
        presetsListTemplate.tabImage = UIImage(systemName: "star.fill")

        yearsListTemplate = CPListTemplate(title: "Years", sections: makeYearsSections())
        yearsListTemplate.tabTitle = "Years"
        yearsListTemplate.tabImage = UIImage(systemName: "calendar")

        tabBarTemplate = CPTabBarTemplate(templates: [radioListTemplate, presetsListTemplate, yearsListTemplate])
        interfaceController.setRootTemplate(tabBarTemplate, animated: false, completion: nil)

        Task { await vm.load() }
        observeViewModel()
    }

    // MARK: - Radio tab

    private func makeRadioSections() -> [CPListSection] {
        let stations = vm.stationsForCurrentYear
        guard !stations.isEmpty else { return [] }
        let limit = min(stations.count, CPListTemplate.maximumItemCount)
        let items: [CPListItem] = (0..<limit).map { idx in
            let station = stations[idx]
            let item = CPListItem(text: station.name,
                                  detailText: station.frequency ?? station.city ?? "")
            item.isPlaying = station.id == vm.currentStation?.id
            item.handler = { [weak self] _, completion in
                Task { @MainActor [weak self] in
                    await self?.vm.tune(to: idx)
                    completion()
                }
            }
            return item
        }
        return [CPListSection(items: items, header: "\(vm.selectedYear)", sectionIndexTitle: nil)]
    }

    // MARK: - Presets tab

    private func makePresetsSections() -> [CPListSection] {
        let items: [CPListItem] = vm.presets.enumerated().map { idx, preset in
            let n = idx + 1
            if let preset {
                let name = vm.station(for: preset.stationId)?.name ?? preset.stationId
                let item = CPListItem(text: "Preset \(n) · \(name)", detailText: "\(preset.year)")
                item.isPlaying = vm.currentStation?.id == preset.stationId && vm.selectedYear == preset.year
                item.handler = { [weak self] _, completion in
                    Task { @MainActor [weak self] in
                        await self?.vm.tuneToPreset(at: idx)
                        completion()
                    }
                }
                return item
            } else {
                return CPListItem(text: "Preset \(n)", detailText: "Empty")
            }
        }
        return [CPListSection(items: items)]
    }

    // MARK: - Years tab

    private func makeYearsSections() -> [CPListSection] {
        let years = vm.availableYears
        guard !years.isEmpty else { return [] }
        let items: [CPListItem] = years.map { year in
            let item = CPListItem(text: "\(year)", detailText: nil)
            item.handler = { [weak self] _, completion in
                Task { @MainActor [weak self] in
                    self?.pushStationsList(for: year)
                    completion()
                }
            }
            return item
        }
        return [CPListSection(items: items)]
    }

    private func pushStationsList(for year: Int) {
        let stations = vm.stations(for: year)
        let limit = min(stations.count, CPListTemplate.maximumItemCount)
        let items: [CPListItem] = (0..<limit).map { idx in
            let station = stations[idx]
            let item = CPListItem(text: station.name,
                                  detailText: station.frequency ?? station.city ?? "")
            item.handler = { [weak self] _, completion in
                Task { @MainActor [weak self] in
                    guard let self else { completion(); return }
                    vm.selectedYear = year
                    if let tuneIdx = vm.stationsForCurrentYear.firstIndex(where: { $0.id == station.id }) {
                        await vm.tune(to: tuneIdx)
                    }
                    completion()
                }
            }
            return item
        }
        let template = CPListTemplate(
            title: "\(year)",
            sections: [CPListSection(items: items, header: "\(year)", sectionIndexTitle: nil)])
        interfaceController.pushTemplate(template, animated: true, completion: nil)
    }

    // MARK: - Observation

    private func observeViewModel() {
        withObservationTracking {
            _ = vm.currentStation
            _ = vm.selectedYear
            _ = vm.isPowered
            _ = vm.presets
            _ = vm.loadState
            _ = vm.availableYears
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                radioListTemplate.updateSections(makeRadioSections())
                presetsListTemplate.updateSections(makePresetsSections())
                yearsListTemplate.updateSections(makeYearsSections())
                observeViewModel()
            }
        }
    }
}
