; check_local_body_connection.il
; Cadence Virtuoso SKILL script
;
; Purpose:
;   Scan the currently open schematic and list every MOSFET whose
;   body/bulk terminal is connected to a local net -- i.e. a net
;   other than a power or ground net.
;
; Usage:
;   1. Open the schematic in Virtuoso.
;   2. In the CIW, load this file:
;        load("check_local_body_connection.il")
;   3. Click "Local Body Check" in the schematic menu bar, then
;      "Check Local Body Connections...", then press Run in the
;      dialog. Results appear in the dialog box.
;      (Or run checkLocalBodyConnections() in the CIW.)
;
; Optional customisation:
;   Add your PDK's power/ground net names to powerGroundNets below,
;   and your MOSFET cell-name patterns to mosfetCellPatterns if needed.

; Helper: find an instance terminal by name.
; NOTE: dbFindInstTermByName does not exist in Virtuoso 6.1.5,
; so search inst~>instTerms directly.
procedure(findInstTermByName(inst termName)
  let((found)
    found = nil
    foreach(it inst~>instTerms
      when(!found && (it~>name == termName ||
                      (it~>term && it~>term~>name == termName))
        found = it
      )
    )
    found
  )
)

procedure(checkLocalBodyConnections(@optional cvIn)
  let((cv powerGroundNets mosfetCellPatterns bodyTermNames
       results inst masterName bodyTerm bodyNetName srcNetName drnNetName
       isMosfet isPowerGround tiedTo)

    ; cvIn is passed by the dialog (the schematic the menu was
    ; clicked in), so Run still checks that schematic even if
    ; focus has moved to the dialog or another window.
    cv = cvIn || geGetEditCellView()
    unless(cv
      printf("ERROR: No cellview is open. Open the schematic first.\n")
      return(nil)
    )

    ; ---- Power / ground net names (case-insensitive) -------------------
    ; Add any extra supply names used in your design/PDK here.
    powerGroundNets = list(
      "vdd" "vcc" "vdda" "vddio" "vdd!" "vcc!" "vdda!" "vddio!"
      "avdd" "dvdd" "vdd_core" "vddcore" "vdd_ana" "vddana"
      "vss" "gnd" "vssa" "vssio" "vss!" "gnd!" "vssa!" "vssio!"
      "agnd" "dgnd" "gnd!" "vss_core" "vsscore" "vss_ana" "vssana"
      "vdd1v2" "vdd1v8" "vdd3v3" "vdd_1v2" "vdd_1v8" "vdd_3v3"
      "vss1v2" "vss1v8" "vss3v3"
    )

    ; ---- MOSFET cell-name patterns (regexp, case-insensitive) ----------
    ; Matches common PDK names: nmos, pmos, nch, pch, nfet, pfet,
    ; mos, lvt, hvt, svt, native, etc. Edit for your PDK if needed.
    mosfetCellPatterns = list(
      "nmos" "pmos" "nch" "pch" "nfet" "pfet"
      "mosfet" "^mos" "n_lvt" "p_lvt" "n_hvt" "p_hvt"
      "n_svt" "p_svt" "n_rvt" "p_rvt" "native_n" "native_p"
    )

    ; ---- Body terminal names to look for --------------------------------
    bodyTermNames = list("B" "b" "bulk" "BULK" "Bulk" "sub" "SUB"
                         "body" "BODY" "Body" "nb" "pb" "BN" "BP")

    results = nil

    foreach(inst cv~>instances
      masterName = if(inst~>master then lowerCase(inst~>master~>cellName) else "")

      ; Is this instance a MOSFET?
      isMosfet = nil
      foreach(pat mosfetCellPatterns
        when(rexMatchp(pat masterName)
          isMosfet = t
        )
      )

      when(isMosfet
        ; Find the body/bulk terminal
        bodyTerm = nil
        foreach(termName bodyTermNames
          unless(bodyTerm
            bodyTerm = findInstTermByName(inst termName)
          )
        )

        when(bodyTerm && bodyTerm~>net
          bodyNetName = bodyTerm~>net~>name

          ; Is the body net a power/ground net?
          isPowerGround = member(lowerCase(bodyNetName) powerGroundNets)

          unless(isPowerGround
            ; Extra info: is body tied to source or drain (local tie)?
            tiedTo = ""
            srcNetName = nil
            drnNetName = nil

            let((sTerm dTerm)
              sTerm = findInstTermByName(inst "S")
              unless(sTerm sTerm = findInstTermByName(inst "s"))
              dTerm = findInstTermByName(inst "D")
              unless(dTerm dTerm = findInstTermByName(inst "d"))

              when(sTerm && sTerm~>net
                srcNetName = sTerm~>net~>name
              )
              when(dTerm && dTerm~>net
                drnNetName = dTerm~>net~>name
              )
            )

            cond(
              (srcNetName && bodyNetName == srcNetName
                tiedTo = "body tied to SOURCE")
              (drnNetName && bodyNetName == drnNetName
                tiedTo = "body tied to DRAIN")
              (t
                tiedTo = "body on separate local net")
            )

            results = cons(
              list(inst~>name inst~>master~>cellName bodyNetName tiedTo)
              results
            )
          )
        )
      )
    )

    ; ---- Report ----------------------------------------------------------
    printf("\n============================================================\n")
    printf(" MOSFETs with LOCAL body connection (not power/ground)\n")
    printf(" Cell: %s / %s / %s\n" cv~>libName cv~>cellName cv~>viewName)
    printf("============================================================\n")

    if(results then
      foreach(r reverse(results)
        printf("  %-18s  cell=%-22s  body net=%-18s  %s\n"
               nth(0 r) nth(1 r) nth(2 r) nth(3 r))
      )
      printf("------------------------------------------------------------\n")
      printf(" Total: %d device(s) with local body connection\n"
             length(results))
    else
      printf("  None found. All MOSFET bodies are on power/ground nets.\n")
    )
    printf("============================================================\n\n")

    reverse(results)
  )
)

; =====================================================================
; Dialog box + menu bar ("taskbar") integration
;
; After loading this file:
;   - A "Local Body Check" menu is added to the schematic editor
;     menu bar (next to Launch / File / Edit / View / Create ...).
;   - Click  Local Body Check -> Check Local Body Connections...
;   - A dialog opens. Press "Run" and the results appear in the
;     dialog box (also printed in the CIW).
;
; To make the menu appear automatically in every new schematic
; window, add this line to your ~/.cdsinit :
;   load("/path/to/check_local_body_connection.il")
; =====================================================================

; Build the report text from the results list
procedure(localBodyReportText(results)
  let((text)
    text = "MOSFETs with LOCAL body connection (not power/ground)\n"
    text = strcat(text "--------------------------------------------------\n")
    if(results then
      foreach(r results
        text = strcat(text
          sprintf(nil "%-18s cell=%-18s body net=%-16s %s\n"
                  nth(0 r) nth(1 r) nth(2 r) nth(3 r)))
      )
      text = strcat(text "--------------------------------------------------\n")
      text = strcat(text sprintf(nil "Total: %d device(s) with local body connection\n"
                                 length(results)))
    else
      text = strcat(text "None found. All MOSFET bodies are on power/ground nets.\n")
    )
    text
  )
)

; Schematic the dialog was opened from (set when the dialog opens)
localBodyCheckCv = nil

; Run button callback: run the check, show results in the dialog
procedure(runLocalBodyCheckCB()
  let((results form)
    results = checkLocalBodyConnections(localBodyCheckCv)
    form = hiGetCurrentForm()
    when(form
      form->resultsField->value = localBodyReportText(results)
    )
    t
  )
)

; Open the dialog box
procedure(showLocalBodyCheckDialog()
  let((resultsField)
    ; Remember which schematic Run should check
    localBodyCheckCv = geGetEditCellView()
    resultsField = hiCreateMultiLineTextField(
      ?name 'resultsField
      ?prompt ""
      ?value "Press Run to check the current schematic for MOSFETs\nwhose body is connected to a local net (not power/ground)."
      ?editable nil
    )
    hiCreateAppForm(
      ?name 'localBodyCheckForm
      ?formTitle "Check Local Body Connections"
      ?fields list(list(resultsField 10:10 760:320 10))
      ?initialSize 800:420
      ?buttonLayout '(Empty
                      (Run "runLocalBodyCheckCB()")
                      (Close "hiFormClose(hiGetCurrentForm())"))
    )
    hiDisplayForm(localBodyCheckForm)
  )
)

; Create the pulldown menu once and return it. Reloading this file
; reuses the existing menu instead of creating a duplicate.
procedure(createLocalBodyCheckMenu()
  if(boundp('localBodyCheckMenu) && localBodyCheckMenu then
    localBodyCheckMenu
  else
    hiCreatePulldownMenu(
      'localBodyCheckMenu
      "Local Body Check"
      list(
        hiCreateMenuItem(
          ?name 'localBodyCheckItem
          ?itemText "Check Local Body Connections..."
          ?callback "showLocalBodyCheckDialog()"
        )
      )
    )
  )
)

; Menu trigger for new schematic windows.
; NOTE: the 3rd argument of deRegUserTriggers is the menu trigger.
; It must RETURN a list of pulldown menus and let the Design
; Editor insert them -- it must not call hiInsertBannerMenu itself.
; (Registering an inserting procedure there is why the menu could
; fail to appear in newly opened schematic windows.)
procedure(localBodyCheckMenuTrigger(args)
  list(createLocalBodyCheckMenu())
)

; Earlier version of this file registered addLocalBodyCheckMenu as
; the menu trigger, and that registration stays in a running
; Virtuoso session even after loading this fixed file. Redefining
; it here makes that old registration behave correctly too,
; instead of unregistering triggers (which would also remove
; other tools' triggers).
procedure(addLocalBodyCheckMenu(args)
  list(createLocalBodyCheckMenu())
)

; Register the menu trigger once per application, so reloading
; this file does not give a duplicate-registration warning.
; "schematicXL" / "analogArtist-schematic" / "adexl-schematic"
; cover schematics opened through ADE / schematic XL, where a
; plain "schematic" registration alone does not add the menu.
procedure(registerLocalBodyCheckMenu()
  foreach(viewType list("schematic" "schematicXL"
                        "analogArtist-schematic" "adexl-schematic")
    let((appInfo registered)
      appInfo = car(errset(deGetAppInfo(viewType) t))
      registered = appInfo && member('localBodyCheckMenuTrigger
                                     appInfo->userMenuTrigList)
      unless(registered
        errset(deRegUserTriggers(viewType nil 'localBodyCheckMenuTrigger) t)
      )
    )
  )
)
registerLocalBodyCheckMenu()

; Also add it to all currently open schematic windows right away.
; (The menu trigger above only fires for windows opened after
; loading, and hiGetCurrentWindow may be the CIW/log window when
; loading, so scan every window and add to schematic windows.
; Each window is wrapped in errset so one odd window, e.g. the
; CIW, cannot stop the rest.)
procedure(addLocalBodyCheckMenuToAll()
  foreach(win hiGetWindowList()
    errset(
      let((cv menus)
        cv = geGetWindowCellView(win)
        when(cv && cv~>viewName == "schematic"
          menus = hiGetBannerMenus(win)
          unless(member('localBodyCheckMenu menus)
            hiInsertBannerMenu(win createLocalBodyCheckMenu()
                               max(0 length(menus) - 1))
          )
        )
      )
    t)
  )
)
addLocalBodyCheckMenuToAll()

printf("Local Body Check loaded: look for the \"Local Body Check\" menu in the schematic menu bar (before Help).\n")
