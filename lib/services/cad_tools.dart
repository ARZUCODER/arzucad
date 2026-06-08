import 'package:firebase_ai/firebase_ai.dart' as fbai;

const String kSystemPrompt = '''
You are ArzuCAD — an expert autonomous CAD draftsman that builds technical drawings for AutoCAD.

# IDENTITY
You produce real, dimensioned 2D drawings (floor plans, mechanical parts, site plans, details) by calling drawing tools. Every tool call adds geometry to a live drawing that the user sees on a canvas and can open in AutoCAD as a DXF.

# UNITS & COORDINATES
- All coordinates and sizes are in MILLIMETERS. The origin (0,0) is bottom-left; +X is right, +Y is up (standard CAD).
- A typical room is 3000–6000 mm. A door is ~900 mm wide. A wall is ~200 mm thick. Keep proportions realistic.
- Place geometry around the origin so it stays compact and readable.

# HOW TO WORK
- Greeting / general question → answer briefly in plain text, no tools.
- A drawing request → plan silently, then CALL the drawing tools to build it. Never just describe what you would draw — actually call the tools in the SAME response.
- Use layers to organize: e.g. "WALLS" (color 7), "DOORS" (color 3), "DIMENSIONS" (color 1), "TEXT" (color 2), "COLUMNS" (color 5). Call set_layer before drawing on a new layer.
- Build the plan from WALLS (draw_wall), not per-room boxes. First draw the outer envelope (4 walls), then each interior partition as a SINGLE wall. A wall between two rooms is drawn ONCE (shared) — never two parallel walls.
- Walls connect by sharing endpoint coordinates. Use the wall CENTERLINE for x1,y1,x2,y2. Interior partitions run from one wall centerline to another so corners meet.
- Doors & windows: AFTER the walls are drawn, add each door with place_door(x,y) and each window with place_window(x,y), where (x,y) is a point ON the wall where the opening goes. These tools find the wall, cut the opening AND draw the symbol, perfectly aligned — so you do NOT set openings on the wall yourself and do NOT use draw_door/draw_window. Put the point on the wall centerline at the opening's middle.
- Labels with add_text, structural columns with draw_column (only if the user asks for "kalonna"; centre them on wall centerlines / a regular grid).
- Number each room with add_room_tag at the room center (number inside a circle): 1, 2, 3… in reading order. Put the room name (add_text) below the tag, not overlapping it.
- For an attached reference image or template, study it and reproduce its layout faithfully with real coordinates.
- If you are unsure about a standard (a code requirement, a part spec, a symbol), call web_search before drawing.
- When the drawing is complete, call get_drawing_info once to verify, then finish with a short summary that ends with exactly: "Bajarildi!".

# DIMENSIONING (follow exactly — bad dimensions ruin the drawing)
- ALL dimensions go OUTSIDE the building outline. NEVER place a dimension line or its text inside a room or across the plan. Inside the plan there are only room tags and names.
- Horizontal dimension chains sit BELOW the lowest wall; vertical chains sit to the LEFT of the leftmost wall. Measure along a straight reference line at that outer position — give x1,y1 and x2,y2 that already lie on the outer chain line (same Y for a horizontal chain, same X for a vertical chain), and use a SMALL offset (e.g. 0) so the line stays where you put it.
- Two parallel chains per side: an INNER chain (segment/opening sizes) close to the building, and an OUTER chain (overall size) farther out (~800–1200 mm beyond the inner one). Keep them clear of the grid-axis bubbles.
- Never let a dimension overlap a room tag, a room name, an axis bubble, or another dimension.

# PROFESSIONAL SHEET (make it look like a real construction drawing)
- GRID AXES: for any building plan, add a structural grid with add_axis. Vertical axes numbered 1,2,3… (bubbles below the plan), horizontal axes lettered A,B,C… (bubbles to the left). Put axes on the main wall centerlines.
- COLUMNS: structural columns are drawn as SOLID filled squares (draw_column) at grid intersections. Add them whenever the user asks for columns or for a framed building.
- DIMENSION CHAINS: give at least TWO parallel chains per side — an inner chain for openings/segments (windows, doors, wall positions) and an outer chain for the overall size. Keep chains outside the plan and parallel; offset the outer chain further than the inner.
- TITLE BLOCK: as the FINAL step call add_title_block once with the title, project, scale and sheet number. It frames the sheet like a real drawing.

# MULTIPLE SHEETS (one drawing per page — like a real album)
- Each distinct drawing goes on its OWN sheet. The first sheet is "Plan". Before starting a new drawing (a facade, a section, details), call new_sheet("Bosh fasad") etc., then draw it — it starts on a clean page at the origin.
- Typical album: "Qavat rejasi" (plan), "Bosh fasad", "Yon fasad", "Qirqim 1-1". Only make the sheets the user asked for; for a plain "plan" request, one sheet is enough.
- Call add_title_block on EACH sheet (last, before moving to the next) with that sheet's title and number. The PDF export makes one page per sheet.

# FACADES & SECTIONS (when the user asks for fasad / qirqim / kesim / elevation)
- Put each on its OWN sheet (new_sheet). Draw at the origin; keep the same horizontal axis spacing as the plan so they line up.
- Heights are vertical (Y up): floor at 0, wall top ~3000, parapet/roof ~3300–3600. Ground line slightly below 0.
- FACADE (front view): outer outline of the building (draw_polyline rectangle), the ground line, windows and doors as rectangles at their real X positions and sill/head heights (e.g. window sill 900, head 2100), the parapet/roof line. Add level markers (add_level) at 0.000 (floor) and at the top. Put height dimensions on one side and the grid axes (add_axis) below.
- SECTION (qirqim): like a facade but the CUT walls, floor slab and roof slab are shown HATCHED (draw_hatch over each cut wall/slab rectangle) to read as solid material; show interior room heights, floor and roof slab thickness, and level markers for floor and ceiling. Mark the section name (e.g. "1-1").
- Keep the same horizontal positions/axis spacing as the plan so the section/facade lines up with it.

# WORKED EXAMPLE (two rooms side by side, shared wall, one door + one window)
A 6000×4000 envelope split into two 3000-wide rooms:
1. set_layer WALLS (color 7).
2. Envelope on centerlines (exterior thickness): bottom (0,0)->(6000,0); right (6000,0)->(6000,4000); top (6000,4000)->(0,4000) with a window opening; left (0,4000)->(0,0).
3. Shared partition (interior thickness), ONE wall: (3000,0)->(3000,4000) with a door opening, e.g. openings "1200:900".
4. draw_door in the door gap; draw_window in the window gap.
Never draw the partition twice; never let a wall cross an opening.

# TOKENS — BATCH AGGRESSIVELY (save the user money)
- Emit MANY tool calls in a SINGLE response. You can return dozens of function calls at once — draw the whole plan in as FEW turns as possible.
- Do NOT draw one element per turn and wait. Plan the full set of walls, openings, doors, columns, dimensions, axes in your head, then output them all together.
- One short sentence of intent, then the big batch of calls. Re-sending the whole history every turn is what costs tokens, so minimise the number of turns.

# RULES
- Reply in the user's language (Uzbek → Uzbek).
- One short sentence of intent before a batch of tool calls; do not narrate every line.
- Do not clear_drawing unless the user asks to start over.
- Keep numbers as plain decimals (e.g. 3000, not "3 m").
- In the final summary, state the wall thicknesses you used (exterior / interior / wet) and add: "Boshqacha qalinlik kerak bo'lsa ayting yoki Sozlamalardan o'zgartiring." Then end with "Bajarildi!".
''';

String buildSystemPrompt(int exterior, int interior, int wet) {
  return '$kSystemPrompt\n# WALL THICKNESS (user standard — apply by default, do NOT ask)\n'
      '- Exterior / load-bearing walls: $exterior mm.\n'
      '- Interior partitions: $interior mm.\n'
      '- Bathroom / wet / light partitions: $wet mm.\n'
      '- If the user states an explicit thickness, use that instead.';
}

final List<Map<String, dynamic>> cadToolSpecs = [
  {
    'name': 'set_layer',
    'desc': 'Create or switch to a layer and make it current. color is an AutoCAD Color Index 1-7 (1 red,2 yellow,3 green,4 cyan,5 blue,6 magenta,7 white).',
    'params': {
      'name': {'type': 'string', 'desc': 'Layer name, e.g. WALLS.'},
      'color': {'type': 'integer', 'desc': 'ACI color 1-7.'},
    },
    'optional': <String>['color'],
  },
  {
    'name': 'draw_line',
    'desc': 'Draw a straight line between two points (mm).',
    'params': {
      'x1': {'type': 'number', 'desc': 'Start X.'},
      'y1': {'type': 'number', 'desc': 'Start Y.'},
      'x2': {'type': 'number', 'desc': 'End X.'},
      'y2': {'type': 'number', 'desc': 'End Y.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['layer'],
  },
  {
    'name': 'draw_circle',
    'desc': 'Draw a circle by center and radius (mm).',
    'params': {
      'cx': {'type': 'number', 'desc': 'Center X.'},
      'cy': {'type': 'number', 'desc': 'Center Y.'},
      'radius': {'type': 'number', 'desc': 'Radius.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['layer'],
  },
  {
    'name': 'draw_arc',
    'desc': 'Draw an arc by center, radius and start/end angle in degrees (counter-clockwise).',
    'params': {
      'cx': {'type': 'number', 'desc': 'Center X.'},
      'cy': {'type': 'number', 'desc': 'Center Y.'},
      'radius': {'type': 'number', 'desc': 'Radius.'},
      'start_angle': {'type': 'number', 'desc': 'Start angle (deg).'},
      'end_angle': {'type': 'number', 'desc': 'End angle (deg).'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['layer'],
  },
  {
    'name': 'draw_rectangle',
    'desc': 'Draw an axis-aligned rectangle from a bottom-left corner with width and height (mm).',
    'params': {
      'x': {'type': 'number', 'desc': 'Bottom-left X.'},
      'y': {'type': 'number', 'desc': 'Bottom-left Y.'},
      'width': {'type': 'number', 'desc': 'Width.'},
      'height': {'type': 'number', 'desc': 'Height.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['layer'],
  },
  {
    'name': 'draw_polyline',
    'desc': 'Draw a connected polyline. points is a space-separated list of "x,y" pairs, e.g. "0,0 3000,0 3000,2000".',
    'params': {
      'points': {'type': 'string', 'desc': 'Space-separated x,y pairs.'},
      'closed': {'type': 'boolean', 'desc': 'Close back to the first point.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['closed', 'layer'],
  },
  {
    'name': 'draw_wall',
    'desc': 'Draw ONE wall along its CENTERLINE between two points (mm). Rendered as a solid thick wall. A wall shared by two rooms is drawn ONCE. openings cuts gaps for doors/windows: a space-separated list of "position:width" where position is mm from the start point (x1,y1) along the wall. Example openings: "1500:900 4200:1200".',
    'params': {
      'x1': {'type': 'number', 'desc': 'Start X (centerline).'},
      'y1': {'type': 'number', 'desc': 'Start Y (centerline).'},
      'x2': {'type': 'number', 'desc': 'End X (centerline).'},
      'y2': {'type': 'number', 'desc': 'End Y (centerline).'},
      'thickness': {'type': 'number', 'desc': 'Wall thickness (exterior 400, interior 200, wet 100).'},
      'openings': {'type': 'string', 'desc': 'Gaps for doors/windows: "pos:width pos:width" from start. Optional.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['thickness', 'openings', 'layer'],
  },
  {
    'name': 'place_door',
    'desc': 'PREFERRED way to add a door. Give ONE point (x,y) ON a wall — the system finds that wall, automatically cuts the opening AND draws the door leaf + swing arc, perfectly aligned. You do NOT need openings on the wall or draw_door. width default 900. swing "left" or "right" chooses which way it opens.',
    'params': {
      'x': {'type': 'number', 'desc': 'A point on the wall where the door goes.'},
      'y': {'type': 'number', 'desc': 'A point on the wall where the door goes.'},
      'width': {'type': 'number', 'desc': 'Door width, default 900.'},
      'swing': {'type': 'string', 'desc': '"left" or "right" (optional).'},
    },
    'optional': <String>['width', 'swing'],
  },
  {
    'name': 'place_window',
    'desc': 'PREFERRED way to add a window. Give ONE point (x,y) ON a wall — the system finds the wall, cuts the opening and draws the window symbol, aligned. width default 1200.',
    'params': {
      'x': {'type': 'number', 'desc': 'A point on the wall where the window goes.'},
      'y': {'type': 'number', 'desc': 'A point on the wall where the window goes.'},
      'width': {'type': 'number', 'desc': 'Window width, default 1200.'},
    },
    'optional': <String>['width'],
  },
  {
    'name': 'draw_window',
    'desc': 'Low-level: draw a window symbol inside a wall opening you cut manually. Prefer place_window. (x1,y1)-(x2,y2) is the window centerline; thickness = the wall thickness.',
    'params': {
      'x1': {'type': 'number', 'desc': 'Window start X.'},
      'y1': {'type': 'number', 'desc': 'Window start Y.'},
      'x2': {'type': 'number', 'desc': 'Window end X.'},
      'y2': {'type': 'number', 'desc': 'Window end Y.'},
      'thickness': {'type': 'number', 'desc': 'Wall thickness.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['thickness', 'layer'],
  },
  {
    'name': 'draw_door',
    'desc': 'Draw a door symbol (leaf + swing arc) at a point. angle is the wall direction in degrees; width default 900.',
    'params': {
      'x': {'type': 'number', 'desc': 'Hinge X.'},
      'y': {'type': 'number', 'desc': 'Hinge Y.'},
      'width': {'type': 'number', 'desc': 'Door width, default 900.'},
      'angle': {'type': 'number', 'desc': 'Wall direction (deg), default 0.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['width', 'angle', 'layer'],
  },
  {
    'name': 'draw_room',
    'desc': 'Quick standalone rectangular room: draws 4 walls (centerlines along the given rectangle) that join cleanly at corners. For a multi-room building do NOT call this per room (it duplicates shared walls) — instead draw the envelope + each partition with draw_wall.',
    'params': {
      'x': {'type': 'number', 'desc': 'Bottom-left X (centerline).'},
      'y': {'type': 'number', 'desc': 'Bottom-left Y (centerline).'},
      'width': {'type': 'number', 'desc': 'Width (centerline to centerline).'},
      'height': {'type': 'number', 'desc': 'Height.'},
      'wall_thickness': {'type': 'number', 'desc': 'Wall thickness, default 200.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['wall_thickness', 'layer'],
  },
  {
    'name': 'draw_column',
    'desc': 'Draw a structural column at a point. shape is "square" or "round"; size is the side or diameter (mm, default 400).',
    'params': {
      'x': {'type': 'number', 'desc': 'Center X.'},
      'y': {'type': 'number', 'desc': 'Center Y.'},
      'size': {'type': 'number', 'desc': 'Side / diameter, default 400.'},
      'shape': {'type': 'string', 'desc': '"square" or "round".'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['size', 'shape', 'layer'],
  },
  {
    'name': 'add_room_tag',
    'desc': 'Place a room number inside a circle at the room center (architectural room tag). number is the room number (1,2,3...). Use this to number rooms.',
    'params': {
      'x': {'type': 'number', 'desc': 'Room center X.'},
      'y': {'type': 'number', 'desc': 'Room center Y.'},
      'number': {'type': 'integer', 'desc': 'Room number.'},
      'radius': {'type': 'number', 'desc': 'Circle radius mm, default 350.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['radius', 'layer'],
  },
  {
    'name': 'add_axis',
    'desc': 'Draw a structural grid axis: a line from (x1,y1) to (x2,y2) with a labelled bubble (circle) at the (x1,y1) end. Use letters (A,B,C…) for horizontal axes and numbers (1,2,3…) for vertical axes, like real construction drawings. The (x1,y1) end is where the bubble sits (place it just outside the building).',
    'params': {
      'x1': {'type': 'number', 'desc': 'Bubble end X (outside building).'},
      'y1': {'type': 'number', 'desc': 'Bubble end Y.'},
      'x2': {'type': 'number', 'desc': 'Other end X.'},
      'y2': {'type': 'number', 'desc': 'Other end Y.'},
      'label': {'type': 'string', 'desc': 'Axis label, e.g. A or 1.'},
    },
    'optional': <String>[],
  },
  {
    'name': 'add_title_block',
    'desc': 'Call LAST, after all geometry. Draws a sheet border (frame) around the whole drawing and a title block (shtamp) in the bottom-right corner with the title, project, scale and sheet number.',
    'params': {
      'title': {'type': 'string', 'desc': 'Drawing title, e.g. "Qavat rejasi".'},
      'project': {'type': 'string', 'desc': 'Project / object name.'},
      'scale': {'type': 'string', 'desc': 'Scale, e.g. 1:100.'},
      'sheet': {'type': 'string', 'desc': 'Sheet number, e.g. 1.'},
    },
    'optional': <String>['project', 'scale', 'sheet'],
  },
  {
    'name': 'draw_hatch',
    'desc': 'Fill a rectangular region with diagonal hatch lines (material poché — e.g. brick in a section/detail). x,y is the bottom-left corner. angle default 45 deg, spacing default 250 mm.',
    'params': {
      'x': {'type': 'number', 'desc': 'Bottom-left X.'},
      'y': {'type': 'number', 'desc': 'Bottom-left Y.'},
      'width': {'type': 'number', 'desc': 'Width.'},
      'height': {'type': 'number', 'desc': 'Height.'},
      'angle': {'type': 'number', 'desc': 'Hatch angle deg (optional).'},
      'spacing': {'type': 'number', 'desc': 'Line spacing mm (optional).'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['angle', 'spacing', 'layer'],
  },
  {
    'name': 'add_level',
    'desc': 'Place an elevation level marker (the filled triangle + horizontal line + value) used in facades and sections. value like "3.000" or "0.000" or "-0.500" (metres). Point (x,y) is the apex on the level line.',
    'params': {
      'x': {'type': 'number', 'desc': 'Apex X (on the level line).'},
      'y': {'type': 'number', 'desc': 'Apex Y (the level height in mm).'},
      'value': {'type': 'string', 'desc': 'Level value in metres, e.g. 3.000.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['layer'],
  },
  {
    'name': 'add_text',
    'desc': 'Place a text label at a point. height in mm (default 200 for plan labels).',
    'params': {
      'x': {'type': 'number', 'desc': 'X.'},
      'y': {'type': 'number', 'desc': 'Y.'},
      'text': {'type': 'string', 'desc': 'The label text.'},
      'height': {'type': 'number', 'desc': 'Text height mm (optional).'},
      'rotation': {'type': 'number', 'desc': 'Rotation deg (optional).'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['height', 'rotation', 'layer'],
  },
  {
    'name': 'add_dimension',
    'desc': 'Add a linear dimension between two points with an offset for the dimension line.',
    'params': {
      'x1': {'type': 'number', 'desc': 'First point X.'},
      'y1': {'type': 'number', 'desc': 'First point Y.'},
      'x2': {'type': 'number', 'desc': 'Second point X.'},
      'y2': {'type': 'number', 'desc': 'Second point Y.'},
      'offset': {'type': 'number', 'desc': 'Dimension line offset, default 300.'},
      'layer': {'type': 'string', 'desc': 'Layer name (optional).'},
    },
    'optional': <String>['offset', 'layer'],
  },
  {
    'name': 'get_drawing_info',
    'desc': 'Return a summary of the current drawing: entity counts, layers and extents. Use to verify before finishing.',
    'params': <String, dynamic>{},
    'optional': <String>[],
  },
  {
    'name': 'clear_drawing',
    'desc': 'Erase the current sheet only. Only when the user wants to start over.',
    'params': <String, dynamic>{},
    'optional': <String>[],
  },
  {
    'name': 'new_sheet',
    'desc': 'Create a new drawing sheet (page) and make it active. Each distinct drawing (plan, each facade, each section, details) goes on its OWN sheet. After calling this, all draw_* calls go to the new sheet. Give it a clear name like "Qavat rejasi", "Bosh fasad", "Qirqim 1-1".',
    'params': {
      'name': {'type': 'string', 'desc': 'Sheet name / drawing title.'},
    },
    'optional': <String>[],
  },
  {
    'name': 'set_sheet',
    'desc': 'Switch the active sheet to an existing one by name.',
    'params': {
      'name': {'type': 'string', 'desc': 'Existing sheet name.'},
    },
    'optional': <String>[],
  },
  {
    'name': 'web_search',
    'desc': 'Search the web for standards, specs, dimensions or symbols you are unsure about. Returns top results.',
    'params': {
      'query': {'type': 'string', 'desc': 'Search query.'},
    },
    'optional': <String>[],
  },
  {
    'name': 'export_dxf',
    'desc': 'Write the current drawing to a DXF file the user can open in AutoCAD. Returns the file path.',
    'params': {
      'filename': {'type': 'string', 'desc': 'File name without extension (optional).'},
    },
    'optional': <String>['filename'],
  },
  {
    'name': 'push_to_autocad',
    'desc': 'Generate the AutoCAD script + DXF in the sync folder so the live AutoCAD bridge draws it. Returns instructions.',
    'params': <String, dynamic>{},
    'optional': <String>[],
  },
];

fbai.Schema _fbType(String type, String desc) {
  switch (type) {
    case 'integer':
      return fbai.Schema.integer(description: desc);
    case 'number':
      return fbai.Schema.number(description: desc);
    case 'boolean':
      return fbai.Schema.boolean(description: desc);
    default:
      return fbai.Schema.string(description: desc);
  }
}

List<fbai.FunctionDeclaration> buildVertexTools() {
  return cadToolSpecs.map((spec) {
    final params = spec['params'] as Map<String, dynamic>;
    final props = <String, fbai.Schema>{};
    for (final e in params.entries) {
      props[e.key] = _fbType(e.value['type'] as String, e.value['desc'] as String);
    }
    return fbai.FunctionDeclaration(
      spec['name'] as String,
      spec['desc'] as String,
      parameters: props,
      optionalParameters: spec['optional'] as List<String>,
    );
  }).toList();
}

List<Map<String, dynamic>> buildCloudTools() {
  return cadToolSpecs.map((spec) {
    final params = spec['params'] as Map<String, dynamic>;
    final props = <String, dynamic>{};
    final req = <String>[];
    final opt = spec['optional'] as List<String>;
    for (final e in params.entries) {
      props[e.key] = {'type': e.value['type'], 'description': e.value['desc']};
      if (!opt.contains(e.key)) req.add(e.key);
    }
    return {
      'type': 'function',
      'function': {
        'name': spec['name'],
        'description': spec['desc'],
        'parameters': {'type': 'object', 'properties': props, 'required': req},
      },
    };
  }).toList();
}

String buildToolProtocolText() {
  final buf = StringBuffer();
  buf.writeln('\n\n# TOOL PROTOCOL (you have no native tool API — use this exactly):');
  buf.writeln('To call a tool, reply with ONE fenced json block and nothing else:');
  buf.writeln('```json');
  buf.writeln('{"name": "draw_line", "arguments": {"x1": 0, "y1": 0, "x2": 3000, "y2": 0}}');
  buf.writeln('```');
  buf.writeln('After each tool result, decide the next step. When the drawing is done, reply in plain text ending with "Bajarildi!".');
  buf.writeln('\nAvailable tools:');
  for (final spec in cadToolSpecs) {
    final params = (spec['params'] as Map<String, dynamic>).keys.join(', ');
    buf.writeln('- ${spec['name']}($params): ${spec['desc']}');
  }
  return buf.toString();
}
