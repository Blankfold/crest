import SteadyCore
import SwiftUI

/// A date shown as a button that opens a large month calendar. macOS's own date picker
/// calendar is very small and can't be resized.
struct DateField: View {
    let label: LocalizedStringKey
    @Binding var date: Date
    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            HStack(spacing: Spacing.s) {
                Text(date, format: .dateTime.weekday(.abbreviated).day(.twoDigits).month(.twoDigits).year())
                Image(systemName: "calendar")
                    .foregroundStyle(SteadyColor.textSecondary)
            }
            .font(SteadyFont.body)
        }
        .controlSize(.large)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(date.formatted(date: .complete, time: .omitted)))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            CalendarPopover(date: $date) { isOpen = false }
        }
    }
}

/// One month as large day buttons. Arrow keys move the selection; a click picks and closes.
private struct CalendarPopover: View {
    @Binding var date: Date
    let close: () -> Void
    /// Any day of the month shown.
    @State private var month: Date
    @FocusState private var isGridFocused: Bool

    private let clock = SystemClock()
    private var calendar: Calendar { clock.calendar }

    private static let cell = CGSize(width: 42, height: 36)

    init(date: Binding<Date>, close: @escaping () -> Void) {
        _date = date
        _month = State(initialValue: date.wrappedValue)
        self.close = close
    }

    var body: some View {
        VStack(spacing: Spacing.m) {
            header
            grid
            Hairline()
            footer
        }
        .padding(Spacing.l)
        .fixedSize()
        .foregroundStyle(SteadyColor.textPrimary)
        .onAppear { isGridFocused = true }
        .onChange(of: date) { month = date }
    }

    private var header: some View {
        HStack {
            stepButton("chevron.left", "Previous month", by: -1)
            Spacer()
            Text(month, format: .dateTime.month(.wide).year())
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            stepButton("chevron.right", "Next month", by: 1)
        }
    }

    private func stepButton(_ symbol: String, _ label: LocalizedStringKey, by months: Int) -> some View {
        Button {
            month = calendar.date(byAdding: .month, value: months, to: month) ?? month
        } label: {
            Image(systemName: symbol)
                .frame(width: Self.cell.width, height: Self.cell.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private var grid: some View {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Grid(horizontalSpacing: Spacing.xxs, verticalSpacing: Spacing.xxs) {
            GridRow {
                ForEach(0..<7, id: \.self) { column in
                    Text(verbatim: symbols[(first + column) % 7])
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                        .frame(width: Self.cell.width)
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(calendar.monthWeeks(containing: month).enumerated()), id: \.offset) { _, week in
                GridRow {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            dayButton(day)
                        } else {
                            Color.clear.frame(width: Self.cell.width, height: Self.cell.height)
                        }
                    }
                }
            }
        }
        .focusable()
        .focused($isGridFocused)
        .focusEffectDisabled()
        .onMoveCommand(perform: move)
    }

    private func dayButton(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: date)
        let isToday = calendar.isDate(day, inSameDayAs: clock.now)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        return Button {
            date = day
            close()
        } label: {
            Text(verbatim: calendar.component(.day, from: day).formatted())
                .font(SteadyFont.body.weight(isSelected || isToday ? .semibold : .regular))
                .foregroundStyle(isSelected
                    ? AnyShapeStyle(SteadyColor.onAccent) : AnyShapeStyle(SteadyColor.textPrimary))
                .frame(width: Self.cell.width, height: Self.cell.height)
                .background(isSelected ? AnyShapeStyle(SteadyColor.accent) : AnyShapeStyle(.clear), in: shape)
                // Today is outlined, so it isn't told apart by colour alone.
                .overlay(shape.strokeBorder(SteadyColor.textSecondary, lineWidth: isToday && !isSelected ? 1 : 0))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day.formatted(date: .complete, time: .omitted)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var footer: some View {
        HStack(spacing: Spacing.s) {
            DatePicker("Type a date", selection: $date, displayedComponents: .date)
                .datePickerStyle(.field)
                .labelsHidden()
                .fixedSize()
            Spacer()
            Button("Today") {
                date = calendar.noon(of: clock.now)
                month = date
            }
            Button("Done", action: close)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func move(_ direction: MoveCommandDirection) {
        let days = switch direction {
        case .left: -1
        case .right: 1
        case .up: -7
        case .down: 7
        @unknown default: 0
        }
        date = calendar.date(byAdding: .day, value: days, to: date) ?? date
    }
}
