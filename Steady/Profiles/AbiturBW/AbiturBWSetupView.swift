import SteadyCore
import SwiftUI

/// The Abitur BW setup form (PLAN §7.1 step 3): Abitur year, half-year dates, courses, oral
/// exam subjects and the Besondere Lernleistung. All edits go through `AbiturBWSetupEditor`.
struct AbiturBWSetupView: View {
    @Binding var workspace: Workspace
    @State private var showsDates = false

    private typealias Editor = AbiturBWSetupEditor

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            yearSection
            courseSection
            oralSection
            bllSection
        }
    }

    // MARK: Year and dates

    private var yearSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Picker("Abitur year", selection: cohort) {
                ForEach(Array(AbiturBWRules.supportedCohorts), id: \.self) { year in
                    Text(verbatim: String(year)).tag(year)
                }
            }
            .fixedSize()
            StepNote("Other years aren't supported yet.")
            DisclosureRow(isExpanded: $showsDates) {
                Grid(alignment: .leading, horizontalSpacing: Spacing.m, verticalSpacing: Spacing.xs) {
                    ForEach(workspace.terms.sorted { $0.index < $1.index }) { term in
                        GridRow {
                            Text(verbatim: term.name)
                            datePicker("Start of \(term.name)", term: term.id, \.start)
                            Text(verbatim: "–")
                                .accessibilityHidden(true)
                            datePicker("End of \(term.name)", term: term.id, \.end)
                        }
                    }
                }
                .padding(.top, Spacing.s)
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Text("Half-year dates")
            }
        }
    }

    private var cohort: Binding<Int> {
        Binding(
            get: { Editor.state(in: workspace)?.cohort ?? AbiturBWRules.supportedCohorts.lowerBound },
            set: { Editor.setCohort($0, in: &workspace) })
    }

    private func datePicker(
        _ label: LocalizedStringKey, term id: TermID, _ path: WritableKeyPath<Term, Date?>
    ) -> some View {
        DateField(
            label: label,
            date: Binding(
                get: { workspace.terms.first { $0.id == id }?[keyPath: path] ?? Date() },
                set: { date in
                    guard let index = workspace.terms.firstIndex(where: { $0.id == id }) else { return }
                    workspace.terms[index][keyPath: path] = SystemClock().calendar.noon(of: date)
                }))
    }

    // MARK: Courses

    private var courseSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            heading("Courses")
            StepNote("Tick your three advanced courses, then the half-years of every other subject you take. Clicking a subject's name ticks its usual half-years. Your school may split Geography and Civics differently.")
            Text("Advanced courses: \(Editor.leistungsfachCount(in: workspace)) of \(AbiturBWRules.leistungsfachCount)")
                .font(SteadyFont.label)
            Grid(alignment: .leading, horizontalSpacing: Spacing.s, verticalSpacing: Spacing.xs) {
                GridRow {
                    Text("Subject")
                    Text("abiturbw.setup.column.advanced")
                    Text("Half-years")
                        .gridCellColumns(AbiturBWRules.halfYears.count)
                }
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)

                ForEach(Editor.compulsoryAreaSubjects, id: \.key) { row($0, canBeAdvanced: true) }

                GridRow {
                    Text("Electives")
                        .font(SteadyFont.sectionTitle)
                        .padding(.top, Spacing.m)
                        .gridCellColumns(2 + AbiturBWRules.halfYears.count)
                }
                ForEach(Editor.electiveSubjects, id: \.key) { row($0, canBeAdvanced: false) }
            }
        }
    }

    private func row(_ subject: SubjectTemplate, canBeAdvanced: Bool) -> some View {
        let key = subject.key
        let name = String(localized: subject.name)
        let taken = Editor.halfYears(of: key, in: workspace)
        let isAdvanced = Editor.isLeistungsfach(key, in: workspace)
        return GridRow {
            // Not disabled for an advanced course, which would grey out its name; the click
            // just does nothing there.
            Button {
                guard !isAdvanced else { return }
                Editor.setHalfYears(taken.isEmpty ? Editor.defaultHalfYears(key) : [], of: key, in: &workspace)
            } label: {
                Text(verbatim: name)
                    .foregroundStyle(taken.isEmpty ? SteadyColor.textSecondary : SteadyColor.textPrimary)
                    .fixedSize()
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Adds or removes the subject"))

            if canBeAdvanced {
                Toggle(isOn: Binding(
                    get: { isAdvanced },
                    set: { Editor.setLeistungsfach($0, key, in: &workspace) })
                ) {
                    Text("\(name), advanced course")
                }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .gridColumnAlignment(.center)
            } else {
                Color.clear
                    .gridCellUnsizedAxes([.horizontal, .vertical])
            }

            ForEach(Array(AbiturBWRules.halfYears), id: \.self) { halfYear in
                Toggle(isOn: Binding(
                    get: { taken.contains(halfYear) },
                    set: { isOn in
                        let new = isOn ? taken.union([halfYear]) : taken.subtracting([halfYear])
                        Editor.setHalfYears(new, of: key, in: &workspace)
                    })
                ) {
                    Text(verbatim: String(halfYear))
                        .accessibilityLabel(Text("\(name), half-year \(halfYear)"))
                }
                .toggleStyle(ChipToggleStyle())
                .disabled(isAdvanced)
            }
        }
    }

    // MARK: Oral subjects

    private var oralSection: some View {
        let chosen = Set(Editor.state(in: workspace)?.oralSubjects ?? [])
        let choices = Editor.oralChoices(in: workspace)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            heading("Oral exam subjects")
            StepNote("Optional for now: pick two once you know them.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .leading)], alignment: .leading,
                      spacing: Spacing.xs) {
                ForEach(choices, id: \.self) { id in
                    Toggle(isOn: Binding(
                        get: { chosen.contains(id) },
                        set: { Editor.setOral($0, id, in: &workspace) })
                    ) {
                        Text(verbatim: workspace.subjects.first { $0.id == id }?.name ?? "")
                    }
                    .toggleStyle(.checkbox)
                    .disabled(!chosen.contains(id) && chosen.count >= AbiturBWRules.oralExamSubjectCount)
                }
            }
        }
    }

    // MARK: Besondere Lernleistung

    private var bll: BesondereLernleistung? {
        Editor.state(in: workspace)?.besondereLernleistung
    }

    private func setBLL(_ change: (inout BesondereLernleistung) -> Void) {
        guard var value = bll else { return }
        change(&value)
        Editor.setBesondereLernleistung(value, in: &workspace)
    }

    private var bllSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            heading("Special learning achievement")
            Toggle("I'm doing a special learning achievement (Seminarkurs or competition)", isOn: Binding(
                get: { bll != nil },
                set: { Editor.setBesondereLernleistung($0 ? BesondereLernleistung() : nil, in: &workspace) }))
            .toggleStyle(.checkbox)
            if let bll {
                Picker("Where it counts", selection: Binding(
                    get: { bll.placement },
                    set: { placement in setBLL { $0.placement = placement } })
                ) {
                    Text("Let Steady choose").tag(BesondereLernleistung.Placement.automatic)
                    Text("With the courses (Block I)").tag(BesondereLernleistung.Placement.blockI)
                    Text("Instead of an oral exam (Block II)").tag(BesondereLernleistung.Placement.blockII)
                    Text("Not at all").tag(BesondereLernleistung.Placement.notCounted)
                }
                .fixedSize()
                StepNote("Points, if you already have them. A Seminarkurs is entered here, not as a course.")
                pointsPicker("First half-year", value: bll.courseResults.first) { points in
                    setBLL {
                        if let points {
                            $0.courseResults = [points] + $0.courseResults.dropFirst()
                        } else {
                            $0.courseResults = []
                        }
                    }
                }
                pointsPicker("Second half-year", value: bll.courseResults.dropFirst().first) { points in
                    setBLL {
                        $0.courseResults = Array($0.courseResults.prefix(1)) + (points.map { [$0] } ?? [])
                    }
                }
                .disabled(bll.courseResults.isEmpty)
                pointsPicker("Documentation", value: bll.documentation) { points in
                    setBLL { $0.documentation = points }
                }
                pointsPicker("Colloquium", value: bll.colloquium) { points in
                    setBLL { $0.colloquium = points }
                }
            }
        }
    }

    private func pointsPicker(
        _ label: LocalizedStringKey, value: Int?, set: @escaping @MainActor @Sendable (Int?) -> Void
    ) -> some View {
        Picker(label, selection: Binding(get: { value }, set: set)) {
            Text("Not yet").tag(Int?.none)
            ForEach(Array(AbiturBWRules.pointsRange), id: \.self) { points in
                Text(verbatim: String(points)).tag(Int?.some(points))
            }
        }
        .fixedSize()
    }

    private func heading(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(SteadyFont.sectionTitle)
            .accessibilityAddTraits(.isHeader)
    }
}
