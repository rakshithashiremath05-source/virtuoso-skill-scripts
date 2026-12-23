; routing_length.il
; Cadence Virtuoso SKILL script
;
; Purpose:
;   Measure routing length in the current layout cellview.
;   - If routing shapes are selected, measures only the selected shapes.
;   - If nothing is selected, measures all routing shapes in the cell.
;   Reports total length, and length grouped by net and by layer.
;   Lengths are reported in user units (usually microns).
;
; Usage:
;   1. Open the layout in Virtuoso.
;   2. In the CIW: load("routing_length.il")
;   3. Click "Routing Length" in the layout menu bar, then
;      "Measure Routing Length...", then press Run.
;      (Or run measureRoutingLength() in the CIW.)
;
; Notes:
;   Counts path, pathSeg and line shapes (wires). For a path, length is
;   the centreline length through its points. For a pathSeg, length is
;   the distance between its begin and end points. Rectangles/polygons
;   are not counted as routing centreline.
;   Compatible with Virtuoso 6.1.5+.

procedure(routingLengthDist(p1 p2)
  let((dx dy)
    dx = car(p2) - car(p1)
    dy = cadr(p2) - cadr(p1)
    sqrt(dx*dx + dy*dy)
  )
)

procedure(routingLengthShapeLength(shape dbuPerUU)
  let((len pts i)
    len = 0.0
    case(shape~>objType
      ("path"
        pts = shape~>points
        for(i 0 length(pts)-2
          len = len + routingLengthDist(nth(i pts) nth(i+1 pts))
        )
      )
      ("pathSeg"
        len = routingLengthDist(shape~>beginPt shape~>endPt)
      )
      ("line"
        pts = shape~>points
        for(i 0 length(pts)-2
          len = len + routingLengthDist(nth(i pts) nth(i+1 pts))
        )
      )
      (t len = 0.0)
    )
    ; Shape points are in database units; convert to user units.
    if(dbuPerUU && dbuPerUU > 0 then len / dbuPerUU else len)
  )
)

procedure(measureRoutingLength(@optional cvIn)
  let((cv shapes selected dbuPerUU total count
       byNet byLayer netName layerName len entry report
       viaShapes viaCount byVia viaName)
    cv = if(cvIn then cvIn else geGetEditCellView())
    unless(cv
      error("No cellview is open. Open a layout first.\n")
    )
    dbuPerUU = cv~>DBUPerUU

    ; Selected shapes first; otherwise all shapes in the cell.
    selected = geGetSelectedSet()
    shapes = if(selected then
               setof(s selected member(s~>objType list("path" "pathSeg" "line")))
             else
               setof(s cv~>shapes member(s~>objType list("path" "pathSeg" "line")))
             )

    total = 0.0
    count = 0
    byNet = makeTable("byNet" 0.0)
    byLayer = makeTable("byLayer" 0.0)

    foreach(shape shapes
      len = routingLengthShapeLength(shape dbuPerUU)
      when(len > 0
        total = total + len
        count = count + 1
        netName = if(shape~>net then shape~>net~>name else "(no net)")
        layerName = if(shape~>lpp then car(shape~>lpp) else "(no layer)")
        byNet[netName] = byNet[netName] + len
        byLayer[layerName] = byLayer[layerName] + len
      )
    )

    report = sprintf(nil "Routing length report\n")
    report = strcat(report
      sprintf(nil "Cell: %s / %s / %s\n" cv~>libName cv~>cellName cv~>viewName))
    report = strcat(report
      sprintf(nil "Scope: %s\n" if(selected then "selected shapes only" else "all routing in cell")))
    report = strcat(report
      sprintf(nil "Routing shapes counted: %d\n" count))
    ; Via count: selected vias, or all vias in cell if nothing selected.
    viaShapes = if(selected then
                  setof(v selected v~>objType == "via")
                else
                  setof(v cv~>vias t)
                )
    viaCount = length(viaShapes)
    byVia = makeTable("byVia" 0)
    foreach(v viaShapes
      viaName = if(v~>viaHeader && v~>viaHeader~>viaDefName then
                  v~>viaHeader~>viaDefName
                else if(v~>viaDefName then v~>viaDefName else "(via)"))
      byVia[viaName] = byVia[viaName] + 1
    )

    report = strcat(report
      sprintf(nil "TOTAL routing length: %.3f user units (um)\n" total))
    report = strcat(report
      sprintf(nil "TOTAL via count: %d\n\n" viaCount))
    when(viaCount > 0
      report = strcat(report "Vias by type:\n")
      foreach(viaName sort(byVia~>? 'alphalessp)
        report = strcat(report
          sprintf(nil "  %-30s %d\n" viaName byVia[viaName]))
      )
      report = strcat(report "\n")
    )

    report = strcat(report "Length by net:\n")
    foreach(netName sort(byNet~>? 'alphalessp)
      report = strcat(report
        sprintf(nil "  %-30s %12.3f um\n" netName byNet[netName]))
    )

    report = strcat(report "\nLength by layer:\n")
    foreach(layerName sort(byLayer~>? 'alphalessp)
      report = strcat(report
        sprintf(nil "  %-30s %12.3f um\n" layerName byLayer[layerName]))
    )

    printf("%s" report)
    report
  )
)

; ---------- Dialog + menu ----------
unless(boundp('routingLengthForm) routingLengthForm = nil)
unless(boundp('routingLengthCv) routingLengthCv = nil)

procedure(routingLengthRunCB(form)
  let((report)
    report = errset(measureRoutingLength(routingLengthCv) t)
    form~>result~>value =
      if(report then car(report)
      else "Error: open a layout cellview first, then press Run.")
  )
)

procedure(routingLengthShowDialog(@optional cvIn)
  routingLengthCv = if(cvIn then cvIn else geGetEditCellView())
  unless(routingLengthForm
    routingLengthForm = hiCreateAppForm(
      ?name 'routingLengthForm
      ?formTitle "Measure Routing Length"
      ?callback nil
      ?fields list(
        list(hiCreateLabel(
          ?name 'info
          ?labelText "Select routing shapes first, or leave unselected for whole cell. Then press Run.")
          15:15 520:30)
        list(hiCreateMLTextField(
          ?name 'result
          ?prompt ""
          ?value "Press Run to measure routing length.")
          15:55 520:330)
        list(hiCreateButton(
          ?name 'runBtn
          ?buttonText "Run"
          ?callback "routingLengthRunCB(routingLengthForm)")
          15:400 110:35)
        list(hiCreateButton(
          ?name 'closeBtn
          ?buttonText "Close"
          ?callback "hiFormDone(routingLengthForm)")
          140:400 110:35)
      )
      ?initialSize 560:460
    )
  )
  hiDisplayForm(routingLengthForm)
)

procedure(routingLengthMenuCB()
  routingLengthShowDialog(geGetEditCellView())
)

procedure(routingLengthMakeMenu()
  let((menu)
    menu = hiCreatePulldownMenu(
      'routingLengthMenu
      "Routing Length"
      list(
        hiCreateMenuItem(
          ?name 'routingLengthItem
          ?itemText "Measure Routing Length..."
          ?callback "routingLengthMenuCB()")
      )
    )
    menu
  )
)

; Add menu to already-open layout windows, before Help.
procedure(routingLengthAddToOpenWindows()
  let((menu)
    menu = routingLengthMakeMenu()
    foreach(win hiGetWindowList()
      when(win~>cellView && win~>cellView~>viewName == "layout"
        errset(hiInsertBannerMenu(win menu hiGetNumMenus(win)-1))
      )
    )
  )
)

; Register for newly opened layout windows.
errset(deRegUserTriggers("maskLayout" nil nil 'routingLengthMakeMenu))
errset(deRegUserTriggers("layout" nil nil 'routingLengthMakeMenu))
routingLengthAddToOpenWindows()

printf("Routing Length script loaded. Open a layout, use Routing Length > Measure Routing Length..., or run measureRoutingLength()\n")
