import SwiftUI

struct Job: Identifiable, Hashable {
    let id: Int
    let times: [Int]
}

struct PetrovParams {
    let p1: Int
    let p2: Int
    let lambda: Int
    let setTag: Int
}

struct TimeAnalysis {
    let T: [[Int]]
    let makespan: Int
    let totalIdle: Int
    let totalWait: Int
}

struct GanttCell: Identifiable {
    let id = UUID()
    let jobId: Int
    let color: Color
    let positionInBlock: Int
    let blockSize: Int
}



let sampleMatrix7x7: [Job] = [
    Job(id: 1, times: [3, 2, 13, 11, 6, 3, 9]),
    Job(id: 2, times: [14, 13, 6, 7, 8, 6, 2]),
    Job(id: 3, times: [5, 4, 3, 2, 9, 5, 9]),
    Job(id: 4, times: [8, 11, 5, 6, 7, 9, 1]),
    Job(id: 5, times: [4, 4, 3, 3, 5, 6, 7]),
    Job(id: 6, times: [7, 6, 3, 1, 2, 1, 9]),
    Job(id: 7, times: [2, 10, 7, 5, 6, 2, 11]),
]



struct Scheduler {
    let jobs: [Job]
    var n: Int {
        jobs.count
    }
    var m: Int {
        jobs.first?.times.count ?? 0
    }

    private var petrovCache: [Int: PetrovParams] = [:]

    init(jobs: [Job]) {
        self.jobs = jobs
        self.petrovCache = Dictionary(
            uniqueKeysWithValues: jobs.map {
                ($0.id, Self.computePetrov(for: $0, m: jobs.first?.times.count ?? 0))
            }
        )
    }

    private static func computePetrov(for job: Job, m: Int) -> PetrovParams {
        guard m > 0 else {
            return .init(p1: 0, p2: 0, lambda: 0, setTag: 0)
        }

        if m % 2 == 0 {
            let k = m / 2
            let p1 = job.times[0..<k].reduce(0, +)
            let p2 = job.times[k..<m].reduce(0, +)
            let lm  = p2 - p1
            return .init(p1: p1, p2: p2, lambda: lm, setTag: lm == 0 ? 0 : (lm > 0 ? 1 : -1))
        } else {
            let k = (m + 1) / 2
            let p1 = job.times[0..<k].reduce(0, +)
            let p2 = job.times[(m - k)..<m].reduce(0, +)
            let lm  = p2 - p1
            return .init(p1: p1, p2: p2, lambda: lm, setTag: lm == 0 ? 0 : (lm > 0 ? 1 : -1))
        }
    }

    func petrovParams(for job: Job) -> PetrovParams {
        petrovCache[job.id] ?? Self.computePetrov(for: job, m: m)
    }

    func allPetrovParams() -> [(Job, PetrovParams)] {
        jobs.map { ($0, petrovParams(for: $0)) }
    }

    private func splitBySets() -> (d1: [Job], d0: [Job], d2: [Job]) {
        var d1: [Job] = [], d0: [Job] = [], d2: [Job] = []
        for j in jobs {
            let p = petrovParams(for: j)
            if p.lambda > 0 {
                d1.append(j) }
            else if p.lambda == 0 {
                d0.append(j)
            }
            else {
                d2.append(j)
            }
        }
        return (d1, d0, d2)
    }

    private func tieBreak_R1_D10(_ a: Job, _ b: Job) -> Bool {
        let pa = petrovParams(for: a), pb = petrovParams(for: b)
        if pa.p1 != pb.p1 {
            return pa.p1 < pb.p1
        }
        if pa.lambda != pb.lambda {
            return pa.lambda > pb.lambda
        }
        return a.id < b.id
    }
    private func tieBreak_R1_D2(_ a: Job, _ b: Job) -> Bool {
        let pa = petrovParams(for: a), pb = petrovParams(for: b)
        if pa.p2 != pb.p2 {
            return pa.p2 > pb.p2
        }
        if pa.lambda != pb.lambda {
            return pa.lambda > pb.lambda
        }
        return a.id < b.id
    }
    private func tieBreak_R2(_ a: Job, _ b: Job) -> Bool {
        let pa = petrovParams(for: a), pb = petrovParams(for: b)
        if pa.lambda != pb.lambda {
            return pa.lambda > pb.lambda
        }
        if pa.lambda >= 0 {
            if pa.p1 != pb.p1 {
                return pa.p1 < pb.p1
            }
        } else {
            if pa.p2 != pb.p2 {
                return pa.p2 > pb.p2
            }
        }
        return a.id < b.id
    }

    //  Правила Петрова
    func petrovSequence1() -> [Job] {
        let s = splitBySets()
        let left  = (s.d1 + s.d0).sorted(by: tieBreak_R1_D10)
        let right = s.d2.sorted(by: tieBreak_R1_D2)
        return left + right
    }
    func petrovSequence2() -> [Job] {
        jobs.sorted(by: tieBreak_R2)
    }
    func petrovSequence3() -> [Job] {
        let s = splitBySets()
        let part1 = s.d1.sorted {
            petrovParams(for: $0).p1 < petrovParams(for: $1).p1
        }
        let part2 = s.d0.sorted {
            petrovParams(for: $0).p1 < petrovParams(for: $1).p1
        }
        let part3 = s.d2.sorted {
            petrovParams(for: $0).p2 > petrovParams(for: $1).p2
        }
        return part1 + part2 + part3
    }
    func petrovSequence4() -> [Job] {
        var s = splitBySets()
        var pairs: [(Job, Job)] = []
        var singles: [Job] = []

        func popMaxP2(_ arr: inout [Job]) -> Job {
            let idx = arr.indices.max(by: {
                petrovParams(for: arr[$0]).p2 < petrovParams(for: arr[$1]).p2
            })!
            return arr.remove(at: idx)
        }
        func popMinP1(_ arr: inout [Job]) -> Job {
            let idx = arr.indices.min(by: {
                petrovParams(for: arr[$0]).p1 < petrovParams(for: arr[$1]).p1
            })!
            return arr.remove(at: idx)
        }

        while !s.d1.isEmpty {
            let first = popMaxP2(&s.d1)
            if !s.d1.isEmpty {
                pairs.append((first, popMinP1(&s.d1)))
            }
            else {
                singles.append(first)
            }
        }
        if let x = singles.first {
            if !s.d0.isEmpty {
                pairs.append((x, popMinP1(&s.d0))); _ = singles.removeFirst()
            }
            else if !s.d2.isEmpty {
                pairs.append((x, popMinP1(&s.d2))); _ = singles.removeFirst()
            }
        }
        while !s.d0.isEmpty {
            let first = popMaxP2(&s.d0)
            if !s.d0.isEmpty {
                pairs.append((first, popMinP1(&s.d0)))
            }
            else {
                singles.append(first)
            }
        }
        if let x = singles.first, !s.d2.isEmpty {
            pairs.append((x, popMinP1(&s.d2))); _ = singles.removeFirst()
        }

        while !s.d2.isEmpty {
            let first = popMaxP2(&s.d2)
            if !s.d2.isEmpty {
                pairs.append((first, popMinP1(&s.d2)))
            }
            else { singles.append(first) }
        }

        var order = pairs.flatMap {
            [$0.0, $0.1]
        }

        if let dx = singles.first {
            let lamx = petrovParams(for: dx).lambda
            var inserted = false
            for p in stride(from: 0, to: order.count - 3, by: 2) {
                let lamA = petrovParams(for: order[p]).lambda
                let lamB = petrovParams(for: order[p+1]).lambda
                let lamC = petrovParams(for: order[p+2]).lambda
                let lamD = petrovParams(for: order[p+3]).lambda
                if max(lamA, lamB) >= lamx && lamx >= min(lamC, lamD) {
                    order.insert(dx, at: p + 2);
                    inserted = true;
                    break
                }
            }
            if !inserted {
                order.append(dx)
            }
        }
        return order
    }

    func randomSequence() -> [Job] {
        var a = jobs; a.shuffle(); return a
    }

    func bruteForceBest() -> [Job] {
        var best = jobs
        var bestA = analyze(sequence: best)
        func better(_ x: TimeAnalysis, _ y: TimeAnalysis) -> Bool {
            if x.makespan != y.makespan {
                return x.makespan < y.makespan
            }
            if x.totalWait != y.totalWait {
                return x.totalWait < y.totalWait
            }
            return x.totalIdle < y.totalIdle
        }
        for seq in permutations(of: jobs) {
            let A = analyze(sequence: seq)
            if better(A, bestA) {
                bestA = A; best = seq
            }
        }
        return best
    }
    private func permutations(of arr: [Job]) -> [[Job]] {
        if arr.isEmpty {
            return [[]]
        }
        var res: [[Job]] = []
        for i in 0..<arr.count {
            var rest = arr
            let head = rest.remove(at: i)
            for tail in permutations(of: rest) {
                res.append([head] + tail)
            }
        }
        return res
    }


    func analyze(sequence: [Job]) -> TimeAnalysis {
        let n = sequence.count, m = self.m
        
        
        guard n > 0, m > 0 else {
            return .init(T: Array(repeating: Array(repeating: 0, count: m), count: n),
                         makespan: 0, totalIdle: 0, totalWait: 0)
        }

        var T = Array(repeating: Array(repeating: 0, count: m), count: n)
        var lastInCol = Array(repeating: 0, count: m)
        var makespan = 0

        for i in 0..<n {
            var lastInRow = 0
            for j in 0..<m {
                let tij = sequence[i].times[j]
                if tij == 0 {
                    continue
                }
                
                let start = max(lastInCol[j], lastInRow)
                let finish = start + tij
                T[i][j] = finish
                lastInCol[j] = finish
                lastInRow = finish
            }
        }

        if m > 0 {
            for i in 0..<n where sequence[i].times[m-1] != 0 {
                makespan = max(makespan, T[i][m-1])
            }
        }
        if makespan == 0 {
            for i in 0..<n {
                for j in 0..<m {
                    makespan = max(makespan, T[i][j])
                }
            }
        }

        var totalIdle = 0
        for j in 0..<m {
            var finish = 0, busy = 0
            for i in 0..<n {
                let tij = sequence[i].times[j]
                if tij != 0 {
                    finish = max(finish, T[i][j])
                    busy += tij
                }
            }
            totalIdle += max(0, finish - busy)
        }
        var totalWait = 0
        for i in 0..<n {
            var finish = 0, busy = 0
            for j in 0..<m {
                let tij = sequence[i].times[j]
                if tij != 0 {
                    finish = max(finish, T[i][j])
                    busy += tij
                }
            }
            totalWait += max(0, finish - busy)
        }

        return .init(T: T, makespan: makespan, totalIdle: totalIdle, totalWait: totalWait)
    }


    func ganttCells(for sequence: [Job]) -> [[GanttCell]] {
        let n = sequence.count, m = self.m
        var ends = Array(repeating: 0, count: m)
        var lanes: [[GanttCell]] = Array(repeating: [], count: m)

        for i in 0..<n {
            let job = sequence[i]
            var ready = 0
            for j in 0..<m {
                let dur = job.times[j]
                let start = max(ends[j], ready)
                let idle = start - ends[j]
                if idle > 0 {
                    for p in 0..<idle {
                        lanes[j].append(GanttCell(jobId: -1,
                                                  color: .yellow,
                                                  positionInBlock: p,
                                                  blockSize: idle))
                    }
                }
                if dur > 0 {
                    for p in 0..<dur {
                        lanes[j].append(GanttCell(jobId: job.id,
                                                  color: colorFor(job.id),
                                                  positionInBlock: p,
                                                  blockSize: dur))
                    }
                }
                ends[j] = start + dur
                ready   = ends[j]
            }
        }
        return lanes
    }

    private func colorFor(_ id: Int) -> Color {
        switch id % 8 {
        case 1: return .red
        case 2: return .green
        case 3: return .blue
        case 4: return .purple
        case 5: return .brown
        case 6: return .orange
        case 7: return .teal
        default: return .gray
        }
    }
}

struct Cell: View {
    let text: String
    let width: CGFloat
    let bold: Bool
    var body: some View {
        Text(text)
            .font(.caption)
            .fontWeight(bold ? .bold : .regular)
            .frame(width: width, alignment: .center)
            .padding(.vertical, 4)
            .overlay(alignment: .trailing) {
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 1)
            }
    }
}

struct SourceMatrixTable: View {
    let jobs: [Job]
    let colW: CGFloat = 44
    var body: some View {
        let m = jobs.first?.times.count ?? 0
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Cell(text: "di", width: 40, bold: true)
                ForEach(0..<m, id:\.self) {
                    j in Cell(text: "\(j+1)", width: colW, bold: true)
                }
            }
            .background(.ultraThinMaterial)
            ForEach(jobs) { job in
                HStack(spacing: 0) {
                    Cell(text: "\(job.id)", width: 40, bold: false)
                    ForEach(job.times, id:\.self) {
                        t in Cell(text: "\(t)", width: colW, bold: false)
                    }
                }
                .background(Color(NSColor.textBackgroundColor))
            }
        }
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)) }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct ParamsOnlyTable: View {
    let jobs: [Job]
    let colW: CGFloat = 44
    var body: some View {
        let m = jobs.first!.times.count
        let sch = Scheduler(jobs: jobs)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Cell(text: "di", width: 40, bold: true)
                Cell(text: "станки", width: CGFloat(m)*colW, bold: true)
                Cell(text: "Pi1", width: 44, bold: true)
                Cell(text: "Pi2", width: 44, bold: true)
                Cell(text: "λi",  width: 44, bold: true)
            }
            .background(.ultraThinMaterial)
            ForEach(jobs) { job in
                let p = sch.petrovParams(for: job)
                HStack(spacing: 0) {
                    Cell(text: "\(job.id)", width: 40, bold: false)
                    
                    ForEach(job.times, id:\.self) {
                        t in Cell(text: "\(t)", width: colW, bold: false)
                    }
                    
                    Cell(text: "\(p.p1)", width: 44, bold: false)
                    Cell(text: "\(p.p2)", width: 44, bold: false)
                    Cell(text: "\(p.lambda)", width: 44, bold: false)
                }
                .background(Color(NSColor.textBackgroundColor))
            }
        }
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)) }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}


struct GanttRowCells: View {
    let cells: [GanttCell]
    let squareSize: CGSize
    let spacing: CGFloat
    var totalTime: Int? = nil

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(cells) { cell in
                VStack(spacing: 0) {
                    
                    if cell.positionInBlock == cell.blockSize / 2 {
                        Text("\(cell.blockSize)")
                            .font(.caption2)
                            .frame(height: squareSize.height * 0.65)
                    } else {
                        Spacer().frame(height: squareSize.height * 0.65)
                    }

                    Rectangle()
                        .fill(cell.color)
                        .frame(width: squareSize.width, height: squareSize.height)
                        .border(Color.black.opacity(0.6), width: 0.5)
                }
            }

            if let t = totalTime {
                VStack(spacing: 0) {
                    Text("Tтц = \(t)")
                        .font(.caption).bold()
                        .frame(height: squareSize.height * 0.65)
                    Rectangle().fill(.clear)
                        .frame(width: squareSize.width * 2, height: squareSize.height)
                }
            }
        }
    }
}


struct ContentView: View {
    @State var jobs: [Job] = sampleMatrix7x7

    @State private var squareWidth: CGFloat = 10
    private let squareHeight: CGFloat = 12
    private let spacing: CGFloat = 1

    private var sch: Scheduler {
        Scheduler(jobs: jobs)
    }

    private var seqOriginal: [Job] { jobs }
    private var seqR1: [Job] {
        sch.petrovSequence1()
    }
    private var seqR2: [Job] {
        sch.petrovSequence2()
    }
    private var seqR3: [Job] {
        sch.petrovSequence3()
    }
    private var seqR4: [Job] {
        sch.petrovSequence4()
    }
    private var seqSPZ: [Job] {
        sch.randomSequence()
    }
    private var seqBF: [Job] {
        sch.bruteForceBest()
    }

    private func better(_ x: TimeAnalysis, than y: TimeAnalysis) -> Bool {
        if x.makespan != y.makespan {
            return x.makespan < y.makespan
        }
        if x.totalWait != y.totalWait {
            return x.totalWait < y.totalWait
        }
        return x.totalIdle < y.totalIdle
    }

    private var bestPetrov: (name: String, seq: [Job]) {
        let candidates: [(String, [Job])] = [
            ("Петров-1", seqR1), ("Петров-2", seqR2),
            ("Петров-3", seqR3), ("Петров-4", seqR4)
        ]
        return candidates.min(by: {
            better(sch.analyze(sequence: $0.1), than: sch.analyze(sequence: $1.1))
        })!
    }

    private var A0: TimeAnalysis {
        sch.analyze(sequence: seqOriginal)
    }
    private var A1: TimeAnalysis {
        sch.analyze(sequence: bestPetrov.seq)
    }
    private var AB: TimeAnalysis {
        sch.analyze(sequence: seqBF)
    }

    private var lanes0: [[GanttCell]] {
        sch.ganttCells(for: seqOriginal)
    }
    private var lanes1: [[GanttCell]] {
        sch.ganttCells(for: bestPetrov.seq)
    }
    private var lanesB: [[GanttCell]] {
        sch.ganttCells(for: seqBF)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {

                Text("Исходные данные").font(.title2).bold()

                Text("Исходная таблица").font(.headline)
                SourceMatrixTable(jobs: jobs)

                Divider()

                Text("Таблица исходных данных и параметров")
                    .font(.headline)
                ParamsOnlyTable(jobs: jobs)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Последовательности и их длина цикла").font(.headline)
                    ForEach([
                        ("Петров-1", seqR1),
                        ("Петров-2", seqR2),
                        ("Петров-3", seqR3),
                        ("Петров-4", seqR4),
                        ("СПЗ",     seqSPZ),
                        ("Полный перебор", seqBF)
                    ], id: \.0) { name, seq in
                        let a = sch.analyze(sequence: seq)
                        Text("\(name): " + seq.map {
                            "\($0.id)" }.joined(separator: " → ")
                             + "   Tтц=\(a.makespan)")
                            .font(.subheadline)
                    }
                }

                Divider()

                HStack {
                    Text("Масштаб (ширина клетки):")
                    Slider(value: $squareWidth, in: 6...28, step: 1).frame(width: 260)
                    Text("\(Int(squareWidth))").fontDesign(.monospaced)
                }

                Text("График Ганта (исходный порядок)").font(.headline)
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(0..<lanes0.count, id: \.self) { j in
                            Text("\(j+1):")
                            GanttRowCells(
                                cells: lanes0[j],
                                squareSize: CGSize(width: squareWidth, height: squareHeight),
                                spacing: spacing,
                                totalTime: j == lanes0.count - 1 ? A0.makespan : nil
                            )
                        }
                    }.padding(.vertical, 8)
                }
                .background(.regularMaterial, in: .rect(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8).stroke(.quaternary)
                }

                Text("График Ганта (оптимальный порядок: \(bestPetrov.name))").font(.headline)
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(0..<lanes1.count, id: \.self) { j in
                            Text("\(j+1):")
                            GanttRowCells(
                                cells: lanes1[j],
                                squareSize: CGSize(width: squareWidth, height: squareHeight),
                                spacing: spacing,
                                totalTime: j == lanes1.count - 1 ? A1.makespan : nil
                            )
                        }
                    }.padding(.vertical, 8)
                }
                .background(.regularMaterial, in: .rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).stroke(.quaternary) }

                Text("График Ганта (полный перебор)").font(.headline)
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(0..<lanesB.count, id: \.self) { j in
                            Text("\(j+1):")
                            GanttRowCells(
                                cells: lanesB[j],
                                squareSize: CGSize(width: squareWidth, height: squareHeight),
                                spacing: spacing,
                                totalTime: j == lanesB.count - 1 ? AB.makespan : nil
                            )
                        }
                    }.padding(.vertical, 8)
                }
                .background(.regularMaterial, in: .rect(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8).stroke(.quaternary)
                }

                Spacer(minLength: 20)
            }
            .padding(16)
        }
        .frame(minWidth: 1120, minHeight: 860)
    }
}




#Preview {
    ContentView()
}
