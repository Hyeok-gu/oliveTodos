//
//  ContentView.swift
//  oliveTodos
//
//  Created by Daehyeok MacBook on 11/26/25.
//

import SwiftUI

struct TodoItem: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var isDone: Bool = false
    var date: Date
}

final class TodoStore: ObservableObject {
    @Published var todos: [Date: [TodoItem]] = [:]
    @Published var selectedMood: [Date: Int] = [:]

    init() {
        let today = Calendar.current.startOfDay(for: Date())
        let sample = [
            TodoItem(title: "커피 사오기", isDone: false, date: today),
            TodoItem(title: "SwiftUI 레이아웃 다듬기", isDone: false, date: today),
            TodoItem(title: "저녁 장보기", isDone: true, date: today)
        ]
        todos[today] = sample
    }

    func add(_ item: TodoItem) {
        let key = Calendar.current.startOfDay(for: item.date)
        todos[key, default: []].append(item)
    }

    func toggle(_ item: TodoItem) {
        update(item) { $0.isDone.toggle() }
    }

    func delete(_ item: TodoItem) {
        let key = Calendar.current.startOfDay(for: item.date)
        todos[key]?.removeAll { $0.id == item.id }
    }

    private func update(_ item: TodoItem, mutate: (inout TodoItem) -> Void) {
        let key = Calendar.current.startOfDay(for: item.date)
        guard let index = todos[key]?.firstIndex(of: item) else { return }
        mutate(&todos[key]![index])
    }

    func mood(for date: Date) -> Int? {
        let day = Calendar.current.startOfDay(for: date)
        return selectedMood[day]
    }

    func setMood(_ mood: Int, for date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        selectedMood[day] = mood
    }
}

struct ContentView: View {
    @StateObject private var store = TodoStore()

    var body: some View {
        NavigationStack {
            TabView {
                MainPage()
                    .environmentObject(store)
                    .tabItem { Label("홈", systemImage: "house") }

                TodayDetailView(date: Date())
                    .environmentObject(store)
                    .tabItem { Label("Today", systemImage: "calendar") }

                MyPageView()
                    .environmentObject(store)
                    .tabItem { Label("마이페이지", systemImage: "person") }
            }
            .tint(.orange)
        }
    }
}

// MARK: - Main Page

struct MainPage: View {
    @EnvironmentObject private var store: TodoStore
    @State private var currentMonthOffset = 0
    @State private var navigateToToday = false
    @State private var navigateToNewTodo = false

    private var currentMonth: Date {
        Calendar.current.date(byAdding: .month, value: currentMonthOffset, to: Date()) ?? Date()
    }

    var body: some View {
        VStack(spacing: 16) {
            header
            monthSwitcher
            CalendarView(referenceDate: currentMonth) { date in
                let key = Calendar.current.startOfDay(for: date)
                let list = store.todos[key] ?? []
                return CalendarMarker(hasTodos: !list.isEmpty, isDone: list.allSatisfy { $0.isDone })
            }
            .gesture(DragGesture()
                .onEnded { value in
                    if value.translation.width < -40 { currentMonthOffset += 1 }
                    if value.translation.width > 40 { currentMonthOffset -= 1 }
                })
            Spacer()
        }
        .padding()
        .background(Color(.systemBackground))
        .navigationDestination(isPresented: $navigateToToday) {
            TodayDetailView(date: Date())
                .environmentObject(store)
        }
        .navigationDestination(isPresented: $navigateToNewTodo) {
            TodoComposeView(initialDate: Date())
                .environmentObject(store)
        }
    }

    private var header: some View {
        HStack {
            Text("Olive")
                .font(.largeTitle).bold()
            Spacer()
            Button {
                navigateToNewTodo = true
            } label: {
                Label("추가", systemImage: "plus.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundColor(.orange)
            }
            Button {
                navigateToToday = true
            } label: {
                Text("Today")
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.orange.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
    }

    private var monthSwitcher: some View {
        VStack(alignment: .leading, spacing: 8) {
            let formatter = DateFormatter()
            formatter.dateFormat = "YYYY년 MMMM"
            Text(formatter.string(from: currentMonth))
                .font(.title3).bold()
                .padding(.top, 8)
            Text("좌우 스와이프로 월 이동")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Calendar

struct CalendarMarker {
    var hasTodos: Bool
    var isDone: Bool
}

struct CalendarView: View {
    let referenceDate: Date
    var markerProvider: (Date) -> CalendarMarker

    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    var body: some View {
        let days = makeDays()
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(["일","월","화","수","목","금","토"], id: \.self) { weekday in
                Text(weekday).font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(days, id: \.self) { day in
                VStack(spacing: 6) {
                    if let value = day.dayNumber {
                        Text("\(value)")
                            .font(.body)
                            .frame(maxWidth: .infinity)
                        let marker = markerProvider(day.date)
                        Circle()
                            .fill(marker.hasTodos ? (marker.isDone ? Color.green : Color.orange) : Color.gray.opacity(0.15))
                            .frame(width: 10, height: 10)
                    } else {
                        Text("")
                            .frame(maxWidth: .infinity)
                            .frame(height: 24)
                        Circle()
                            .fill(Color.clear)
                            .frame(width: 10, height: 10)
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(.secondarySystemBackground))
                )
            }
        }
    }

    private func makeDays() -> [CalendarDay] {
        let calendar = Calendar.current
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: referenceDate)) ?? Date()
        let weekday = calendar.component(.weekday, from: startOfMonth)
        let range = calendar.range(of: .day, in: .month, for: startOfMonth) ?? 1...30
        let leading = Array(repeating: CalendarDay.empty, count: weekday - 1)
        let days = range.compactMap { day -> CalendarDay in
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: startOfMonth) else { return .empty }
            return CalendarDay(date: date, dayNumber: day)
        }
        return leading + days
    }
}

struct CalendarDay: Hashable {
    var date: Date
    var dayNumber: Int?
    static var empty: CalendarDay { CalendarDay(date: Date(), dayNumber: nil) }
}

// MARK: - Today Detail

struct TodayDetailView: View {
    @EnvironmentObject private var store: TodoStore
    @State private var currentDate: Date
    @State private var showComposer = false

    init(date: Date) {
        _currentDate = State(initialValue: Calendar.current.startOfDay(for: date))
    }

    var body: some View {
        VStack(spacing: 12) {
            header
            todoList
            moodSection
        }
        .padding()
        .background(patternBackground)
        .navigationTitle(formattedDate(currentDate))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showComposer) {
            TodoComposeView(initialDate: currentDate)
                .environmentObject(store)
        }
        .gesture(DragGesture().onEnded { value in
            if value.translation.width < -60 { moveDate(by: 1) }
            if value.translation.width > 60 { moveDate(by: -1) }
        })
    }

    private var header: some View {
        HStack {
            Text(formattedDate(currentDate))
                .font(.headline)
            Spacer()
            Button {
                showComposer = true
            } label: {
                Label("올리브 추가", systemImage: "plus.circle")
            }
        }
    }

    private var todoList: some View {
        let key = Calendar.current.startOfDay(for: currentDate)
        let items = store.todos[key] ?? []
        return List {
            ForEach(items) { item in
                HStack {
                    Button(action: { store.toggle(item) }) {
                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(item.isDone ? .green : .orange)
                            .font(.title2)
                    }
                    VStack(alignment: .leading) {
                        Text(item.title)
                            .font(.body)
                            .foregroundColor(Color(hex: "#333333"))
                        Text("스와이프해서 완료/삭제")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .listRowBackground(patternBackground)
            }
            .onDelete { indexSet in
                indexSet.map { items[$0] }.forEach(store.delete)
            }
        }
        .scrollContentBackground(.hidden)
        .background(patternBackground)
        .listStyle(.plain)
    }

    private var moodSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("오늘의 기분")
                .font(.headline)
            HStack(spacing: 14) {
                ForEach(0..<6) { index in
                    MoodRadio(isSelected: store.mood(for: currentDate) == index, color: moodColor(index)) {
                        store.setMood(index, for: currentDate)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var patternBackground: some View {
        Color(.systemGray6)
            .overlay(
                GeometryReader { proxy in
                    let size = proxy.size
                    let spacing: CGFloat = 8
                    Path { path in
                        for x in stride(from: 0, through: size.width, by: spacing) {
                            for y in stride(from: 0, through: size.height, by: spacing) {
                                path.addEllipse(in: CGRect(x: x, y: y, width: 1, height: 1))
                            }
                        }
                    }
                    .fill(Color(.systemGray3).opacity(0.35))
                }
            )
            .ignoresSafeArea()
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 M월 d일 (E)"
        return formatter.string(from: date)
    }

    private func moveDate(by value: Int) {
        if let next = Calendar.current.date(byAdding: .day, value: value, to: currentDate) {
            withAnimation { currentDate = next }
        }
    }

    private func moodColor(_ index: Int) -> Color {
        switch index {
        case 0: return .orange
        case 1: return .pink
        case 2: return .yellow
        case 3: return .green
        case 4: return .blue
        default: return .purple
        }
    }
}

struct MoodRadio: View {
    var isSelected: Bool
    var color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .strokeBorder(color, lineWidth: 2)
                .background(Circle().fill(isSelected ? color.opacity(0.3) : Color.clear))
                .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Composer

struct TodoComposeView: View {
    @EnvironmentObject private var store: TodoStore
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var title: String = ""

    init(initialDate: Date) {
        _date = State(initialValue: initialDate)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                DatePicker("날짜", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                VStack(alignment: .leading, spacing: 8) {
                    Text("할 일")
                        .font(.headline)
                    TextField("한 줄 메모", text: $title)
                        .textFieldStyle(.roundedBorder)
                }
                Spacer()
                Button(action: save) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("추가하기")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(title.isEmpty ? Color.gray.opacity(0.2) : Color.orange)
                    .foregroundColor(title.isEmpty ? .gray : .white)
                    .cornerRadius(12)
                }
                .disabled(title.isEmpty)
            }
            .padding()
            .navigationTitle("올리브 추가")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    private func save() {
        let item = TodoItem(title: title, isDone: false, date: date)
        store.add(item)
        dismiss()
    }
}

// MARK: - My Page

struct MyPageView: View {
    @EnvironmentObject private var store: TodoStore
    @State private var oliveStyle: Int = 0
    @State private var fontSize: Double = 16
    @State private var fontWeight: Font.Weight = .regular

    var body: some View {
        Form {
            Section(header: Text("올리브 버튼 스타일")) {
                Picker("스타일", selection: $oliveStyle) {
                    Text("기본").tag(0)
                    Text("잎사귀").tag(1)
                    Text("채운 원").tag(2)
                }
                .pickerStyle(.segmented)
                PreviewOlive(style: oliveStyle)
                    .frame(height: 60)
            }

            Section(header: Text("폰트")) {
                HStack {
                    Text("폰트 크기")
                    Slider(value: $fontSize, in: 14...24, step: 1) {
                        Text("폰트 크기")
                    }
                }
                Picker("굵기", selection: $fontWeight) {
                    Text("Light").tag(Font.Weight.light)
                    Text("Regular").tag(Font.Weight.regular)
                    Text("Bold").tag(Font.Weight.bold)
                }
                .pickerStyle(.segmented)
                Text("미리보기: Olive 투두리스트")
                    .font(.system(size: fontSize, weight: fontWeight))
                    .foregroundColor(Color(hex: "#333333"))
            }

            Section(header: Text("감정 기록 현황")) {
                let moods = store.selectedMood
                if moods.isEmpty {
                    Text("아직 선택된 기분이 없어요")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(moods.keys.sorted(), id: \.self) { date in
                        HStack {
                            Text(shortDate(date))
                            Spacer()
                            Circle()
                                .fill(moodColor(moods[date] ?? 0))
                                .frame(width: 16, height: 16)
                        }
                    }
                }
            }
        }
        .navigationTitle("마이페이지")
    }

    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter.string(from: date)
    }

    private func moodColor(_ index: Int) -> Color {
        switch index {
        case 0: return .orange
        case 1: return .pink
        case 2: return .yellow
        case 3: return .green
        case 4: return .blue
        default: return .purple
        }
    }
}

struct PreviewOlive: View {
    var style: Int

    var body: some View {
        HStack(spacing: 12) {
            olive
            Text("올리브")
                .font(.headline)
                .foregroundColor(Color(hex: "#333333"))
            Spacer()
        }
        .padding()
    }

    @ViewBuilder
    private var olive: some View {
        switch style {
        case 1:
            Image(systemName: "leaf.fill")
                .foregroundColor(.green)
                .font(.title)
        case 2:
            Circle()
                .fill(Color.orange)
                .frame(width: 36, height: 36)
                .overlay(Image(systemName: "checkmark").foregroundColor(.white))
        default:
            Image(systemName: "circle")
                .foregroundColor(.orange)
                .font(.title)
        }
    }
}

// MARK: - Helpers

extension Color {
    init(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hexSanitized.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    ContentView()
}
