// 中文课程作业、实验报告与测试（考试）卷通用版式（第 4 版）
// 字体：优先 Noto Serif SC / Noto Serif CJK SC；可用 --input serif="字体名" 覆盖。
// 颜色约定：正文、标题、表格、题注、页眉页脚一律黑色；只有代码语法高亮和数据曲线允许带颜色。

#let serif = (sys.inputs.at("serif", default: "Noto Serif SC"), "Noto Serif CJK SC", "Source Han Serif SC")
#let sans = ("Noto Sans CJK SC", "Noto Sans SC", "Source Han Sans SC")
#let mono = (sys.inputs.at("mono", default: "Ubuntu Mono"), "DejaVu Sans Mono")
#let book-bottom = 24mm
#let book-side = 26mm
#let ink = black
#let rulec = black
#let sep = [#h(1.05em)·#h(1.05em)]

// ---------- 页眉页脚 ----------
// 在每个一级标题后放 #mark("第 1 章　章节名")，页眉右侧显示该文字；
// 首页不显示页眉。奇偶页镜像：奇数页左为文档题名、右为章节；偶数页对调。
#let mark(rh) = [#metadata((rh: rh)) <rh>]

#let _current-mark() = {
  let pg = here().page()
  let ms = query(<rh>)
  let on = ms.filter(m => m.location().page() == pg and m.location().position().y < 160pt)
  if on.len() > 0 { return on.first().value }
  let before = ms.filter(m => m.location().page() < pg)
  if before.len() > 0 { before.last().value } else { none }
}

// 在手动分页的长页内，把少量余量分配到节与节之间。短页应先补齐实际内容。
#let balance() = v(1fr)

// ---------- 三线表 ----------
// tbl([题注], (1fr, 2fr), ([列 1], [列 2]), [a], [b], ...)
#let tbl(caption, cols, header, ..cells, align-cols: left, lbl: none) = {
  let f = figure(
    caption: caption,
    kind: table,
    table(
      columns: cols,
      align: align-cols,
      stroke: none,
      inset: (x: 7pt, y: 3.6pt),
      table.hline(stroke: 0.95pt + rulec),
      table.header(..header.map(h => text(font: sans, weight: "bold", h))),
      table.hline(stroke: 0.45pt + rulec),
      ..cells,
      table.hline(stroke: 0.95pt + rulec),
    ),
  )
  if lbl == none { f } else { [#f #lbl] }
}

// ---------- 图片 ----------
// 照片按原文件放入，只设显示宽度，不裁剪、不压缩、不替换。
#let subfig(path, cap, width: 100%) = block(breakable: false)[
  #image(path, width: width)
  #v(-0.3em)
  #align(center, text(size: 9.5pt, cap))
]
#let pair(a, b, gutter: 11.6pt) = grid(columns: (1fr, 1fr), column-gutter: gutter, a, b)

// ---------- 资料来源 / 核查材料（小字、上细线） ----------
#let evidence(body, label: "核查材料") = block(width: 100%, above: 1em, inset: (top: 6pt), stroke: (top: 0.5pt + luma(150)))[
  #set par(first-line-indent: 0pt, justify: true, leading: 0.6em)
  #set text(size: 9.5pt)
  #text(font: sans, weight: "bold", label)#h(1em)#body
]

// ---------- 原始日志节选 ----------
// 直接从数据文件读取整行，避免手抄时间戳出错。idx 为 1 起的行号数组。
#let log-lines(path, idx) = {
  let ls = read(path).replace("\r", "").replace("\u{feff}", "").split("\n")
  raw(idx.map(i => ls.at(i - 1)).join("\n"), block: true)
}

// ---------- 附录代码页 ----------
// 从源文件读取 from–to 行，保持原样（不重新格式化）。行号与原文件一致；
// 超过 92 字符的行只在逗号、分号后允许折行，续行不重复行号。语法高亮保留颜色。
#let code-page(path, from, to, title, info: none, desc: none, lang: "cpp", row-gap: 5pt, fill-page: false, note: none, lbl: none) = {
  let lines = read(path).replace("\r", "").split("\n")
  let ls = lines.slice(from - 1, calc.min(to, lines.len()))
  let name = path.split("/").last()
  block(width: 100%, above: 1.2em, below: 0.35em, breakable: false, sticky: true)[
    #if lbl != none [#metadata(none) #lbl]
    #grid(columns: (1fr, auto), align: (left + bottom, right + bottom),
      text(font: sans, size: 11.5pt, weight: "bold", tracking: 0.15pt, title),
      text(font: mono, size: 10pt, tracking: 0pt)[#if info != none [#info#h(0.8em)·#h(0.8em)]#name#h(0.75em)#text(font: serif, size: 9pt)[第 #from–#to 行]])
  ]
  if desc != none {
    block(width: 100%, above: 0.35em, below: 0.45em, sticky: true, {
      set par(first-line-indent: 0pt, justify: true, leading: 0.6em)
      text(size: 10pt, desc)
    })
  }
  let soft(l) = if l.len() > 92 { l.replace(",", ",\u{200b}").replace(";", ";\u{200b}") } else { l }
  {
    set par(leading: 0.38em, justify: false, first-line-indent: 0pt, hanging-indent: 2em)
    show raw.where(block: false): set text(size: 8.2pt, tracking: -0.39pt)
    let listing(gap) = block(width: 100%, above: 0.6em, below: 0pt, inset: (x: 6pt, y: 6pt), fill: luma(247), stroke: (left: 0.65pt + luma(150)), breakable: true,
      grid(columns: (2.1em, 1fr), column-gutter: 0.65em, row-gutter: gap,
        ..ls.enumerate().map(((i, l)) => (
          align(right, text(font: mono, size: 7.8pt, str(from + i))),
          if l.trim() == "" { text(font: mono, size: 8pt, sym.space.nobreak) } else { raw(soft(l), lang: lang) },
        )).flatten()))
    if fill-page and ls.len() > 1 {
      // 末段代码只在版心剩余空间充足时增加行间距，避免短代码被过度拉伸。
      context {
        let room = page.height - book-bottom - here().position().y
        let extra = (room - measure(width: page.width - 2 * book-side, listing(row-gap)).height) / (ls.len() - 1)
        listing(row-gap + calc.clamp(extra.pt(), 0, 3) * 1pt)
      }
    } else {
      listing(row-gap)
    }
  }
  if note != none {
    set par(first-line-indent: 0pt, justify: true, leading: 0.62em)
    block(width: 100%, above: 0.6em, below: 0.9em, note)
  }
}

// ---------- 折线图 ----------
// 由 CSV 直接绘制，不平滑。
// series：((列名, 标签, 颜色, 下限, 上限, 刻度数组), ...)
// x：横轴列名；x-scale：把该列换算成刻度单位的除数（毫秒换分钟为 60000）；
// x-step：刻度间隔（换算后单位）；x-unit：刻度后缀。
#let line-chart(path, x: "x", x-scale: 1, x-step: 1, x-unit: "", series: (),
                width: 330pt, height: 58pt, mark-extremes: true) = {
  let rows = csv(path, row-type: dictionary)
  let xr = rows.map(r => float(r.at(x)))
  let x0 = xr.first()
  let span = xr.last() - x0
  let xpos(v) = (v - x0) / span * width
  let ticks-x = range(0, int(calc.floor(span / x-scale / x-step)) + 1).map(k => k * x-step)
  let plot(col, color, lo, hi, ticks) = box(width: width, height: height, {
    let vals = rows.map(r => float(r.at(col)))
    let ypos(v) = height - (v - lo) / (hi - lo) * height
    for t in ticks { place(top + left, dy: ypos(t), line(length: width, stroke: 0.4pt + luma(215))) }
    for k in ticks-x {
      place(top + left, dx: xpos(x0 + k * x-scale), line(angle: 90deg, length: height, stroke: (paint: luma(225), thickness: 0.4pt, dash: "dotted")))
    }
    let segs = range(vals.len()).map(i => (xpos(xr.at(i)), ypos(vals.at(i))))
    place(top + left, curve(fill: color.transparentize(86%), stroke: none,
      curve.move((segs.first().at(0), height)), ..segs.map(s => curve.line(s)), curve.line((segs.last().at(0), height)), curve.close()))
    place(top + left, curve(stroke: (paint: color, thickness: 0.9pt, join: "round"),
      curve.move(segs.first()), ..segs.slice(1).map(s => curve.line(s))))
    if mark-extremes {
      let imax = vals.position(v => v == calc.max(..vals))
      let imin = vals.position(v => v == calc.min(..vals))
      for (i, dy) in ((imax, -10pt), (imin, 3pt)) {
        let (px, py) = segs.at(i)
        place(top + left, dx: px - 1.6pt, dy: py - 1.6pt, circle(radius: 1.6pt, fill: color, stroke: 0.5pt + white))
        place(top + left, dx: calc.min(px + 3pt, width - 30pt), dy: py + dy, text(size: 7pt, str(calc.round(vals.at(i), digits: 3))))
      }
    }
  })
  let ylabels(lo, hi, ticks) = box(width: 34pt, height: height, {
    for t in ticks { place(top + right, dy: height - (t - lo) / (hi - lo) * height - 4.5pt, text(size: 8pt, str(t))) }
  })
  set text(size: 8.5pt)
  v(0.4em)
  let cells = ()
  for (col, label, color, lo, hi, ticks) in series {
    cells += ([#box(width: 10pt, height: 2pt, fill: color, baseline: -2pt) #label], ylabels(lo, hi, ticks), plot(col, color, lo, hi, ticks))
  }
  let xaxis = box(width: width, height: 10pt, {
    for k in ticks-x {
      place(top + left, dx: xpos(x0 + k * x-scale) - 20pt, box(width: 40pt, align(center, text(size: 8pt)[#k#x-unit])))
    }
  })
  grid(columns: (62pt, 34pt, width), column-gutter: 4pt, row-gutter: 16pt, align: (left + horizon, right, left),
    ..cells, [], [], xaxis)
}

// ---------- 测试（考试）卷组件 ----------
// 题号与分值：#question(1, score: 10)[题干]
#let question(no, body, score: none) = block(width: 100%, above: 1em, below: 0.6em, breakable: true)[
  #set par(first-line-indent: 0pt, hanging-indent: 1.6em)
  #text(weight: "bold")[#no.]#h(0.5em)#if score != none [（#score 分）]#body
]
// 小题：#sub("a")[题干]
#let sub(no, body) = block(width: 100%, above: 0.5em, below: 0.4em, inset: (left: 1.6em))[
  #set par(first-line-indent: 0pt, hanging-indent: 1.6em)
  （#no）#h(0.3em)#body
]
// 选项：#choices([A 项], [B 项], [C 项], [D 项])，cols 为每行个数
#let choices(..opts, cols: 4) = block(inset: (left: 1.6em), above: 0.4em, below: 0.6em, grid(
  columns: (1fr,) * cols, row-gutter: 0.55em,
  ..opts.pos().enumerate().map(((i, o)) => [#"ABCDEFGH".at(i). #o])))
// 答题区：留出 n 行横线
#let answer-lines(n: 4) = block(width: 100%, above: 0.4em, below: 0.8em, inset: (left: 1.6em),
  stack(spacing: 0pt, ..range(n).map(_ => block(width: 100%, height: 2.2em, stroke: (bottom: 0.4pt + luma(170))))))
// 解答（作业或参考答案）
#let solution(body, label: "解") = block(width: 100%, above: 0.5em, below: 0.8em, inset: (left: 1.6em))[
  #set par(first-line-indent: 0pt)
  #text(weight: "bold", label)：#body
]
// 得分表：#score-table((10, 20, 30, 40))，默认按大题“一、二、三……”编号
#let score-table(scores, labels: none) = align(center, table(
  columns: (1fr,) * (scores.len() + 2),
  align: center + horizon, stroke: none, inset: (x: 5pt, y: 5pt),
  table.hline(stroke: 0.95pt + rulec),
  table.header([题号], ..(if labels == none { "一二三四五六七八九十".clusters().slice(0, scores.len()) } else { labels }).map(i => [#i]), [总分]),
  table.hline(stroke: 0.45pt + rulec),
  [分值], ..scores.map(v => [#v]), [#scores.sum()],
  [得分], ..range(scores.len() + 1).map(_ => []),
  table.hline(stroke: 0.95pt + rulec),
))

// ---------- 主版式 ----------
#let assignment(
  course: "AI驱动单片机及接口技术",
  teacher: "罗开武",
  category: "",
  title: "",
  topic: "",  // 实验题目。留空时沿用测试卷或旧版题名区。
  subtitle: "",
  author: "唐炳林",
  class: "24信息工程专升本",
  student-id: "20260205028",
  date: "",
  running-head: true,   // 第 2 页起显示页眉（文档题名 + 当前章节）
  footer-name: true,    // 页脚显示姓名 · 学号（试卷设为 false）
  heading-numbering: "1.1",  // 章节标题自带编号（如“测试 1”“第一题”）时设为 none
  body,
) = {
  set document(title: title, author: author)
  set page(
    paper: "a4",
    margin: (top: 23mm, bottom: book-bottom, left: book-side, right: book-side),
    header-ascent: 35%,
    footer-descent: 40%,
    header: if running-head { context {
      let pg = here().page()
      if pg == 1 { return }
      let m = _current-mark()
      set text(font: sans, size: 9pt, tracking: 0.2pt)
      let (l, r) = (title, if m == none { "" } else { m.rh })
      if calc.even(pg) { (l, r) = (r, l) }
      block(width: 100%, below: 0pt)[
        #grid(columns: (1fr, auto), l, r)
        #v(-5pt)
        #line(length: 100%, stroke: 0.5pt + rulec)
      ]
    } },
    footer: context {
      let pg = here().page()
      set text(font: sans, size: 9pt, tracking: 0.2pt)
      let num = text(font: serif, size: 11pt, weight: "bold", str(pg))
      if pg == 1 and topic != "" and teacher != "" {
        return grid(columns: (1fr, auto), [指导教师　#teacher], num)
      }
      if pg == 1 or not running-head { return align(center, num) }
      let who = if footer-name { (author, student-id).filter(x => x != "").join([#h(0.8em)·#h(0.8em)]) } else { [] }
      if calc.even(pg) { grid(columns: (auto, 1fr), num, align(right, who)) }
      else { grid(columns: (1fr, auto), who, num) }
    },
  )
  set text(font: serif, lang: "zh", region: "CN", size: 11pt, tracking: 0.12pt, fill: ink)
  set par(justify: true, leading: 0.69em, spacing: 0.8em, first-line-indent: (amount: 2em, all: true))

  set heading(numbering: heading-numbering)
  show heading: set text(font: sans, weight: "bold", tracking: 0.15pt)
  show heading: set par(first-line-indent: 0pt)
  show heading.where(level: 1): set text(size: 15.5pt)
  show heading.where(level: 1): set block(above: 1.2em, below: 0.65em)
  show heading.where(level: 2): set text(size: 12pt)
  show heading.where(level: 2): set block(above: 0.95em, below: 0.5em)
  show heading.where(level: 3): set text(size: 11pt)
  show heading.where(level: 3): set block(above: 0.95em, below: 0.5em)

  set math.equation(numbering: "(1)")

  // 图表：表格题注在上且整表不拆；图片默认浮动到本页底部，以填满版心、避免页底空白
  show figure.caption: set text(font: sans, size: 9.5pt)
  show figure: set block(above: 0.85em, below: 0.85em)
  show figure.where(kind: table): set figure(supplement: [表], gap: 0.45em)
  show figure.where(kind: table): set block(breakable: false)
  show figure.where(kind: table): set figure.caption(position: top, separator: h(1em))
  show figure.where(kind: image): set figure(supplement: [图], gap: 0.55em, placement: bottom)
  show figure.where(kind: image): set figure.caption(separator: h(1em))
  set place(clearance: 1.2em)
  show table: set text(size: 10pt)
  show table: set par(first-line-indent: 0pt, justify: false)

  show raw: set text(font: mono, size: 9.1pt, tracking: 0pt)
  show raw.where(block: false): set text(size: 9.4pt)
  show raw.where(block: true): set par(first-line-indent: 0pt, justify: false, leading: 0.42em)
  show raw.where(block: true): set block(width: 100%, breakable: true, inset: 8pt, fill: luma(247), stroke: (left: 0.65pt + luma(150)))

  // 课程作业采用四行居中题名区，测试卷和旧版入口仍可使用分栏信息。
  let field(label, value) = if value != "" {
    [#text(font: sans, size: 10pt, weight: "bold", label)#h(0.75em)#value]
  }
  if topic != "" {
    let byline = (author, class, student-id, date).filter(it => it != "")
    block(width: 100%, breakable: false, below: 5mm)[
      #set par(justify: false, first-line-indent: 0pt, leading: 0.42em)
      #align(center)[
        #text(size: 10.5pt, tracking: 1pt)[#course#if course != "" and title != "" [#sep]#title]
        #v(6mm)
        #text(size: 24pt, weight: "bold", tracking: 0.35pt, topic)
        #if subtitle != "" [
          #v(3.5mm)
          #text(size: 11pt, tracking: 0.45pt, subtitle)
        ]
        #if byline.len() > 0 [
          #v(5mm)
          #text(size: 10.5pt, tracking: 0.35pt, byline.join(sep))
        ]
      ]
      #v(5mm)
      #line(length: 100%, stroke: 0.55pt + ink)
    ]
  } else {
    block(width: 100%, breakable: false, below: 5mm)[
      #set par(justify: false, first-line-indent: 0pt, leading: 0.46em)
      #align(center)[
        #text(size: 25pt, weight: "bold", tracking: 1.5pt, title)
        #if subtitle != "" [
          #v(3.8mm)
          #text(font: sans, size: 13pt, tracking: 0.3pt, subtitle)
        ]
      ]
      #v(7mm)
      #set text(size: 11pt, tracking: 0pt)
      #grid(columns: (1fr, 1.55fr, auto), row-gutter: 11pt,
        ..(if course != "" or teacher != "" {(
          grid.cell(colspan: 2, field("课程", course)), field("教师", teacher),
        )} else {()}),
        ..(if author != "" or class != "" or student-id != "" {(
          field("姓名", author), field("班级", class), field("学号", student-id),
        )} else {()}),
        ..(if date != "" or category != "" {(
          grid.cell(colspan: 2, field("类别", category)), field("日期", date),
        )} else {()}),
      )
      #v(3mm)
      #line(length: 100%, stroke: 0.85pt + ink)
    ]
  }

  body
}

// 作业和测试共用题名规则。序号填中文数字，实验主题另放在副标题。
#let task-title(ordinal, kind: "作业") = {
  assert(kind in ("作业", "测试"), message: "类别应为作业或测试")
  "第" + ordinal + "次" + kind
}

// 完整程序按页分组。文件从第 1 行开始，续页从上一段的下一行接排。
// 每段指定 path、title，可选 stop（本段末行）、gap（行距）、lang（语法）。
#let program-pages(pages) = {
  assert(pages.len() > 0, message: "请列出本次实验的全部程序文件")
  let ends = (:)
  let totals = (:)
  for (i, parts) in pages.enumerate() {
    assert(parts.len() > 0, message: "附录页不能为空")
    if i > 0 {
      pagebreak()
      mark("附录")
    }
    for (j, part) in parts.enumerate() {
      let path = part.path
      if path not in totals {
        let src = read(path).replace("\r", "").replace(regex("\n$"), "")
        totals.insert(path, src.split("\n").len())
      }
      let first = ends.at(path, default: 0) + 1
      let last = part.at("stop", default: totals.at(path))
      assert(first <= last and last <= totals.at(path), message: path + " 的分页行号无效")
      code-page(path, first, last, part.title, lang: part.at("lang", default: "cpp"),
        row-gap: part.at("gap", default: 5pt), fill-page: j == parts.len() - 1)
      ends.insert(path, last)
    }
  }
  for (path, total) in totals {
    assert(ends.at(path) == total, message: path + " 尚未排到文件末行")
  }
}
