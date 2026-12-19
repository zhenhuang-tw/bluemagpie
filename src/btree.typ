// src/btree.typ
// 括號樹狀圖（「父 ─┬ 子」式的分類圖），以清單語法撰寫；純 Typst，不需其他套件。
// Bracket tree diagrams (classification charts of the "parent ─┬ children" kind),
// written with list syntax; pure Typst, no other packages needed.
//
//   #btree[
//     - 基本權功能
//       - 主觀功能
//       - 客觀功能
//   ]
//
// 縮排一層即下一層；最上層有多項時共用一個無標題的括號。整張圖是一個 box，不會跨頁斷開。
// One indent level is one tree level; several top-level items share one untitled bracket.
// The whole diagram is a single box and never breaks across pages.

// ---- 把清單內容轉成樹 / Convert list content into a tree ----
#let _is-blank(c) = c == [ ] or c.func() in (parbreak, linebreak) or (c.has("text") and c.text.trim() == "")

#let _trim(xs) = {
  while xs.len() > 0 and _is-blank(xs.first()) { xs = xs.slice(1) }
  while xs.len() > 0 and _is-blank(xs.last()) { xs = xs.slice(0, -1) }
  xs
}

#let _children(c) = if c.has("children") and c.func() != list { c.children } else { (c,) }

#let _items(body) = {
  // 回傳 body 中所有 list.item / Return every list.item in body
  let out = ()
  for c in _children(body) {
    if c.func() == list { out += c.children }
    else if c.func() == list.item { out.push(c) }
  }
  out
}

#let _node(item) = {
  let label = ()
  let kids = ()
  for c in _children(item.body) {
    if c.func() == list { kids += c.children.map(_node) }
    else if c.func() == list.item { kids.push(_node(c)) }
    else { label.push(c) }
  }
  (label: _trim(label).join(), kids: kids)
}

// ---- 排版（數值單位 pt，y 向下）/ Layout (numbers in pt, y grows downward) ----
#let _layout(node, x, top, st) = {
  let body = if node.label == none { none } else {
    box({
      set par(leading: st.leading * 1pt)
      text(top-edge: "ascender", bottom-edge: "descender", node.label)
    })
  }
  let (lw, lh) = if body == none { (0, 0) } else {
    let m = measure(body)
    (m.width / 1pt, m.height / 1pt)
  }
  if node.kids.len() == 0 {
    return (items: ((x: x, y: top, body: body),), lines: (), h: lh, cy: top + lh / 2, w: x + lw)
  }
  // 父 ─(stem)─ 豎線 ─(tick)─ 子 / parent ─(stem)─ bar ─(tick)─ child
  let px = if lw == 0 { x } else { x + lw + st.pad }
  let bx = if lw == 0 { x } else { px + st.stem }
  let kx = bx + st.tick + st.pad

  let place-kids(t0) = {
    let res = ()
    let t = t0
    let prev = none
    for k in node.kids {
      // 兄弟之一還有下一層時多留空，分組較清楚 / Extra space when either sibling has children, so groups read clearly
      if prev != none and (prev.kids.len() > 0 or k.kids.len() > 0) { t += st.group }
      let r = _layout(k, kx, t, st)
      res.push(r + (top: t))
      t += r.h + st.gap
      prev = k
    }
    res
  }
  let ks = place-kids(top)
  let cy = (ks.first().cy + ks.last().cy) / 2
  let shift = calc.max(0, top - (cy - lh / 2))
  if shift > 0 { ks = place-kids(top + shift); cy += shift }

  let items = if body == none { () } else { ((x: x, y: cy - lh / 2, body: body),) }
  let lines = ()
  if lw > 0 { lines.push(((px, cy), (bx, cy))) }
  if ks.len() > 1 { lines.push(((bx, ks.first().cy), (bx, ks.last().cy))) }
  for k in ks {
    lines.push(((bx, k.cy), (kx - st.pad, k.cy)))
    items += k.items
    lines += k.lines
  }
  let bottom = calc.max(ks.last().top + ks.last().h, cy + lh / 2)
  (items: items, lines: lines, h: bottom - top, cy: cy, w: calc.max(x + lw, ..ks.map(k => k.w)))
}


// 參數 / Parameters（皆為長度 / all lengths）
//   stem      父節點到豎線的橫線長 / line from parent to the bar
//   tick      豎線到子節點的小橫線長 / tick from the bar to each child
//   pad       文字與線之間的空隙 / gap between text and lines
//   row-gap   兄弟節點的上下間距 / vertical gap between siblings
//   group-gap 兄弟之一有下一層時再加的間距 / extra gap when a sibling has children
//   leading   標籤內以 \ 換行時的行距 / line spacing inside a label broken with \
//   stroke    線條樣式 / line stroke
#let btree(
  stem: 0.5em, tick: 0.5em, pad: 0.3em, row-gap: 0.15em, group-gap: 0.25em, leading: 0.25em,
  stroke: 0.6pt + black,
  body,
) = context {
  let its = _items(body)
  assert(its.len() > 0, message: "btree：內容須寫成清單（- 項目）/ btree: the body must be a list (- item)")
  let tree = if its.len() == 1 { _node(its.first()) } else { (label: none, kids: its.map(_node)) }
  let v(l) = l.to-absolute() / 1pt
  let st = (stem: v(stem), tick: v(tick), pad: v(pad), gap: v(row-gap), group: v(group-gap), leading: v(leading))
  let r = _layout(tree, 0, 0, st)
  // 基線對齊根節點中線，行內使用時與前後文字齊平 / Baseline at the root's midline, so inline use sits level with the text
  box(width: r.w * 1pt, height: r.h * 1pt, baseline: (r.h - r.cy) * 1pt - 0.35em, {
    for (a, b) in r.lines {
      place(line(start: (a.at(0) * 1pt, a.at(1) * 1pt), end: (b.at(0) * 1pt, b.at(1) * 1pt), stroke: stroke))
    }
    for it in r.items { place(dx: it.x * 1pt, dy: it.y * 1pt, it.body) }
  })
}
