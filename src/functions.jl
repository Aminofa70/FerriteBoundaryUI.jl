function interactive_boundary_selector!(grid, Fb, V)

    face_node_ids(f::QuadFace) = [f[1], f[2], f[3], f[4]]
    face_node_ids(f::TriangleFace) = [f[1], f[2], f[3]]
    face_node_ids(f) = collect(f)

    facet_map = Dict{Set{Int}, Ferrite.FacetIndex}()
    for (cell_id, cell) in enumerate(grid.cells)
        for (facet_id, facet_nodes) in enumerate(Ferrite.facets(cell))
            facet_map[Set(facet_nodes)] = Ferrite.FacetIndex(cell_id, facet_id)
        end
    end

    function fb_to_facetindex(fi)
        key = Set(face_node_ids(Fb[fi]))
        return get(facet_map, key, nothing)
    end

    function face_normal(verts)
        e1 = verts[2] - verts[1]
        e2 = verts[3] - verts[1]
        n = cross(e1, e2)
        nn = norm(n)
        return nn < 1.0e-12 ? Vec3f(0, 0, 1) : Vec3f(n / nn)
    end

    function face_points(fi, pts, Fb)
        return [pts[n] for n in face_node_ids(Fb[fi])]
    end

    function face_centroid(fi, pts, Fb)
        fp = face_points(fi, pts, Fb)
        s = Vec3f(0, 0, 0)
        for p in fp
            s += Vec3f(p[1], p[2], p[3])
        end
        s /= length(fp)
        return Point3f(s[1], s[2], s[3])
    end

    function build_points_from_selection(sel_idx, pts, Fb)
        new_pts = Point3f[]
        for fi in sel_idx
            append!(new_pts, face_points(fi, pts, Fb))
        end
        isempty(new_pts) && push!(new_pts, Point3f(NaN, NaN, NaN))
        return new_pts
    end

    function build_mesh_from_selection(sel_idx, pts, Fb)
        faces = [Fb[i] for i in sel_idx]
        isempty(faces) && (faces = Fb[1:0])
        return GeometryBasics.Mesh(pts, faces)
    end

    union_sorted(a::Vector{Int}, b::Vector{Int}) = sort!(collect(union(Set(a), Set(b))))
    setdiff_sorted(a::Vector{Int}, b::Vector{Int}) = sort!(collect(setdiff(Set(a), Set(b))))

    pts_f64 = [Vec3(Float64(v[1]), Float64(v[2]), Float64(v[3])) for v in V]
    pts = [Point3f(v[1], v[2], v[3]) for v in V]
    n_bfaces = length(Fb)

    face_normals = [face_normal([pts[n] for n in face_node_ids(Fb[i])]) for i in 1:n_bfaces]
    face_centroids = [face_centroid(i, pts, Fb) for i in 1:n_bfaces]

    n_bfaces = length(Fb)

    ###########################################################################
    X_axis = getindex.(V, 1)
    Y_axis = getindex.(V, 2)
    Z_axis = getindex.(V, 3)

    xmin, xmax = minimum(X_axis), maximum(X_axis)
    ymin, ymax = minimum(Y_axis), maximum(Y_axis)
    zmin, zmax = minimum(Z_axis), maximum(Z_axis)

    dx, dy, dz = xmax - xmin, ymax - ymin, zmax - zmin
    diag_len = sqrt(dx^2 + dy^2 + dz^2)
    scale_ref = max(diag_len, 1.0e-6)
    max_radius = scale_ref / 2

    sx = max(dx / 40, 1.0e-6)
    sy = max(dy / 40, 1.0e-6)
    sz = max(dz / 40, 1.0e-6)

    cx, cy, cz = (xmin + xmax) / 2, (ymin + ymax) / 2, (zmin + zmax) / 2

    println(
        "Mesh bounds: X=[$(round(xmin, digits = 2)), $(round(xmax, digits = 2))]  " *
            "Y=[$(round(ymin, digits = 2)), $(round(ymax, digits = 2))]  " *
            "Z=[$(round(zmin, digits = 2)), $(round(zmax, digits = 2))]"
    )
    println(
        "Center: ($(round(cx, digits = 2)), $(round(cy, digits = 2)), $(round(cz, digits = 2)))  " *
            "max_radius=$(round(max_radius, digits = 2))"
    )
    println("Boundary faces: $n_bfaces   Facet map size: $(length(facet_map))")

    ###########################################################################
    # Box state Observables (like Doc2)
    box_xmin_obs = Observable(xmin)
    box_xmax_obs = Observable(xmax)
    box_ymin_obs = Observable(ymin)
    box_ymax_obs = Observable(ymax)
    box_zmin_obs = Observable(zmin)
    box_zmax_obs = Observable(zmax)

    ###########################################################################

    fig = Figure(size = (1400, 800))
    ax = Axis3(fig[2, 1], viewmode = :free)

    Mb = GeometryBasics.Mesh(pts, Fb)
    mesh!(ax, Mb, color = (:gray, 0.2), transparency = true, shading = false)
    wireframe!(ax, Mb, color = :black, linewidth = 1)

    ###########################################################################
    color1 = :steelblue3
    color1a = :midnightblue
    color2 = :orange
    color2a = :firebrick4
    tab_gl = GridLayout(fig[1, 1])
    tab_sphere = Button(tab_gl[1, 1], label = "● SPHERE / ELLIPSOID")
    tab_box = Button(tab_gl[1, 2], label = "■ BOX")
    tab_cyl = Button(tab_gl[1, 3], label = "⌭ CYLINDER")
    tab_normal = Button(tab_gl[1, 4], label = "↗ NORMAL DIRECTION")
    tab_slab = Button(tab_gl[1, 5], label = "▭ SLAB")

    active_color = :dodgerblue
    inactive_color = :gray70

    for b in (tab_sphere, tab_box, tab_cyl, tab_normal, tab_slab)
        b.buttoncolor[] = inactive_color
        b.labelcolor[] = :white
    end

    sphere_tab_active = Observable(false)
    box_tab_active = Observable(false)
    cyl_tab_active = Observable(false)
    normal_tab_active = Observable(false)
    slab_tab_active = Observable(false)

    nan3 = [Point3f(NaN, NaN, NaN)]

    # ---------------- SPHERE ----------------
    n_circle = 80
    circle_t = range(0, 2pi, length = n_circle)

    xy_pts = Observable(copy(nan3))
    xz_pts = Observable(copy(nan3))
    yz_pts = Observable(copy(nan3))
    center_sph = Observable(Point3f[Point3f(cx, cy, cz)])

    p_xy = lines!(ax, xy_pts, color = :dodgerblue, linewidth = 2)
    p_xz = lines!(ax, xz_pts, color = :dodgerblue, linewidth = 2)
    p_yz = lines!(ax, yz_pts, color = :dodgerblue, linewidth = 2)
    p_center = meshscatter!(ax, center_sph, color = :dodgerblue, markersize = max(scale_ref * 0.02, 1.0e-4))

    sphere_plots = (p_xy, p_xz, p_yz, p_center)

    fig_sphere = Figure(size = (420, 320))
    sg_sphere = SliderGrid(
        fig_sphere[1, 1],
        (
            label = "Center X", range = xmin:sx:xmax, format = "{:.2f}", startvalue = cx,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Y", range = ymin:sy:ymax, format = "{:.2f}", startvalue = cy,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Z", range = zmin:sz:zmax, format = "{:.2f}", startvalue = cz,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Radius XY", range = 0.0:sx:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        (
            label = "Top Z radius", range = 0.0:sz:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        (
            label = "Bottom Z radius", range = 0.0:sz:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        tellheight = false,
    )

    ssx, ssy, ssz, ssr, sszt, sszb = sg_sphere.sliders

    function update_sphere!()
        return FerriteBoundaryUI.show_sphere!(
            xy_pts, xz_pts, yz_pts, center_sph,
            ssx.value[], ssy.value[], ssz.value[],
            ssr.value[], sszt.value[], sszb.value[],
            circle_t
        )
    end

    popup_sphere = Ref{Union{Nothing, GLMakie.Screen}}(nothing)

    # ---------------- BOX ----------------
    box_lines = Observable(copy(nan3))
    p_box = lines!(ax, box_lines, color = :red, linewidth = 2)
    p_box.visible = false

    fig_box = Figure(size = (350, 220))
    sg_box = SliderGrid(
        fig_box[1, 1],
        (
            label = "X min", range = xmin:sx:xmax, format = "{:.2f}", startvalue = xmin,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "X max", range = xmin:sx:xmax, format = "{:.2f}", startvalue = xmax,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Y min", range = ymin:sy:ymax, format = "{:.2f}", startvalue = ymin,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Y max", range = ymin:sy:ymax, format = "{:.2f}", startvalue = ymax,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Z min", range = zmin:sz:zmax, format = "{:.2f}", startvalue = zmin,
            color_active_dimmed = color2, color_active = color2a,
        ),
        (
            label = "Z max", range = zmin:sz:zmax, format = "{:.2f}", startvalue = zmax,
            color_active_dimmed = color2, color_active = color2a,
        ),
        tellheight = false,
    )

    sxmin, sxmax, symin, symax, szmin, szmax = sg_box.sliders

    function update_box!()
        return FerriteBoundaryUI.show_box!(
            box_lines,
            min(sxmin.value[], sxmax.value[]),
            max(sxmin.value[], sxmax.value[]),
            min(symin.value[], symax.value[]),
            max(symin.value[], symax.value[]),
            min(szmin.value[], szmax.value[]),
            max(szmin.value[], szmax.value[])
        )
    end

    popup_box = Ref{Union{Nothing, GLMakie.Screen}}(nothing)

    # ---------------- CYLINDER ----------------
    cyl_top = Observable(copy(nan3))
    cyl_bot = Observable(copy(nan3))
    cyl_side = Observable(copy(nan3))

    p_top = lines!(ax, cyl_top, color = :red, linewidth = 2)
    p_bot = lines!(ax, cyl_bot, color = :red, linewidth = 2)
    p_side = lines!(ax, cyl_side, color = :red, linewidth = 1)

    cyl_plots = (p_top, p_bot, p_side)
    for p in cyl_plots
        p.visible = false
    end

    cyl_axis = Observable(:z)

    fig_cyl = Figure(size = (380, 280))
    sg_cyl = SliderGrid(
        fig_cyl[1, 1],
        (
            label = "Center X", range = xmin:sx:xmax, format = "{:.2f}", startvalue = cx,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Y", range = ymin:sy:ymax, format = "{:.2f}", startvalue = cy,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Z", range = zmin:sz:zmax, format = "{:.2f}", startvalue = cz,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Radius", range = 0.0:sx:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        (
            label = "Half length", range = 0.0:sz:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        tellheight = false,
    )
    scx, scy, scz, scr, sch = sg_cyl.sliders

    axis_gl_cyl = GridLayout(fig_cyl[2, 1], tellwidth = false)
    Label(axis_gl_cyl[1, 1], "Axis", halign = :left)
    btn_cx = Button(axis_gl_cyl[1, 2], label = "X", width = 50)
    btn_cy = Button(axis_gl_cyl[1, 3], label = "Y", width = 50)
    btn_cz = Button(axis_gl_cyl[1, 4], label = "Z", width = 50)

    function update_cylinder!()
        return FerriteBoundaryUI.show_cylinder!(
            cyl_top, cyl_bot, cyl_side,
            scx.value[], scy.value[], scz.value[],
            scr.value[], sch.value[], cyl_axis[]
        )
    end

    popup_cyl = Ref{Union{Nothing, GLMakie.Screen}}(nothing)

    # ---------------- NORMAL / PLANE ----------------
    plane_lines = Observable(copy(nan3))
    normal_pts = Observable(Point3f[Point3f(NaN, NaN, NaN), Point3f(NaN, NaN, NaN)])

    p_plane = lines!(ax, plane_lines, color = :red, linewidth = 2)
    p_normal = lines!(ax, normal_pts, color = :purple, linewidth = 3)

    plane_plots = (p_plane, p_normal)
    for p in plane_plots
        p.visible = false
    end

    plane_normal = Observable(Vec3f(0, 0, 1))

    fig_plane = Figure(size = (420, 320))
    sg_plane = SliderGrid(
        fig_plane[1, 1],
        (
            label = "Point X", range = xmin:sx:xmax, format = "{:.2f}", startvalue = cx,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Point Y", range = ymin:sy:ymax, format = "{:.2f}", startvalue = cy,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Point Z", range = zmin:sz:zmax, format = "{:.2f}", startvalue = cz,
            color_active_dimmed = color1, color_active = color1a,
        ),
        tellheight = false,
    )

    spx, spy, spz = sg_plane.sliders

    dir_gl = GridLayout(fig_plane[2, 1], tellwidth = false)
    Label(dir_gl[1, 1], "Normal", halign = :left)

    btn_px = Button(dir_gl[1, 2], label = "+X", width = 55)
    btn_nx = Button(dir_gl[1, 3], label = "-X", width = 55)
    btn_py = Button(dir_gl[1, 4], label = "+Y", width = 55)
    btn_ny = Button(dir_gl[1, 5], label = "-Y", width = 55)
    btn_pz = Button(dir_gl[2, 2], label = "+Z", width = 55)
    btn_nz = Button(dir_gl[2, 3], label = "-Z", width = 55)

    function update_plane!()
        return show_plane!(
            plane_lines, normal_pts,
            spx.value[], spy.value[], spz.value[],
            plane_normal[],
            xmin, xmax, ymin, ymax, zmin, zmax
        )
    end

    popup_plane = Ref{Union{Nothing, GLMakie.Screen}}(nothing)

    # ---------------- SLAB ----------------
    slab_p1 = Observable(copy(nan3))
    slab_p2 = Observable(copy(nan3))
    slab_side = Observable(copy(nan3))

    p_p1 = lines!(ax, slab_p1, color = :red, linewidth = 2)
    p_p2 = lines!(ax, slab_p2, color = :red, linewidth = 2)
    p_slab_side = lines!(ax, slab_side, color = :red, linewidth = 1)

    slab_plots = (p_p1, p_p2, p_slab_side)
    for p in slab_plots
        p.visible = false
    end

    slab_axis = Observable(:z)

    fig_slab = Figure(size = (380, 280))
    sg_slab = SliderGrid(
        fig_slab[1, 1],
        (
            label = "Center X", range = xmin:sx:xmax, format = "{:.2f}", startvalue = cx,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Y", range = ymin:sy:ymax, format = "{:.2f}", startvalue = cy,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Center Z", range = zmin:sz:zmax, format = "{:.2f}", startvalue = cz,
            color_active_dimmed = color1, color_active = color1a,
        ),
        (
            label = "Half thickness", range = 0.0:sx:max_radius, format = "{:.2f}", startvalue = max_radius / 4,
            color_active_dimmed = color2, color_active = color2a,
        ),
        tellheight = false,
    )

    slx, sly, slz, slh = sg_slab.sliders

    axis_gl_slab = GridLayout(fig_slab[2, 1], tellwidth = false)
    Label(axis_gl_slab[1, 1], "Axis", halign = :left)
    btn_sx = Button(axis_gl_slab[1, 2], label = "X", width = 50)
    btn_sy = Button(axis_gl_slab[1, 3], label = "Y", width = 50)
    btn_sz = Button(axis_gl_slab[1, 4], label = "Z", width = 50)

    function update_slab!()
        return show_slab!(
            slab_p1, slab_p2, slab_side,
            slx.value[], sly.value[], slz.value[],
            slh.value[], slab_axis[],
            xmin, xmax, ymin, ymax, zmin, zmax
        )
    end

    popup_slab = Ref{Union{Nothing, GLMakie.Screen}}(nothing)

    # ---------------- INIT ----------------
    Base.invokelatest(update_sphere!)
    Base.invokelatest(update_box!)
    Base.invokelatest(update_cylinder!)
    Base.invokelatest(update_plane!)
    Base.invokelatest(update_slab!)

    for p in sphere_plots
        p.visible = false
    end
    p_box.visible = false
    for p in cyl_plots
        p.visible = false
    end
    for p in plane_plots
        p.visible = false
    end
    for p in slab_plots
        p.visible = false
    end

    function refresh_tabs!()
        tab_sphere.buttoncolor[] = sphere_tab_active[] ? active_color : inactive_color
        tab_box.buttoncolor[] = box_tab_active[] ? active_color : inactive_color
        tab_cyl.buttoncolor[] = cyl_tab_active[] ? active_color : inactive_color
        tab_normal.buttoncolor[] = normal_tab_active[] ? active_color : inactive_color
        return tab_slab.buttoncolor[] = slab_tab_active[] ? active_color : inactive_color
    end

    ###########################################################################

    preview_selection = Observable(Int[])
    preview_pts = Observable(Point3f[Point3f(NaN, NaN, NaN)])
    preview_mesh = Observable(GeometryBasics.Mesh(pts, Fb[1:0]))
    preview_face_color = Observable((:orange, 0.6))

    built_selection = Observable(Int[])
    built_pts = Observable(Point3f[Point3f(NaN, NaN, NaN)])
    built_mesh = Observable(GeometryBasics.Mesh(pts, Fb[1:0]))

    unified_selection = Observable(Int[])
    unified_pts = Observable(Point3f[Point3f(NaN, NaN, NaN)])
    unified_mesh = Observable(GeometryBasics.Mesh(pts, Fb[1:0]))

    pt_size_preview = max(scale_ref * 0.008, 1.0e-4)

    mesh!(ax, unified_mesh; color = (:deepskyblue, 0.35), transparency = true, shading = false)
    meshscatter!(ax, unified_pts; color = :deepskyblue3, markersize = pt_size_preview)

    mesh!(ax, built_mesh; color = (:red, 0.35), transparency = true, shading = false)
    meshscatter!(ax, built_pts; color = :red, markersize = pt_size_preview)

    meshscatter!(ax, preview_pts; color = :green, markersize = pt_size_preview)
    mesh!(ax, preview_mesh; color = preview_face_color, transparency = true, shading = false)

    preview_label = Observable("Preview: 0 faces")
    built_label = Observable("Built set: 0 faces")
    unified_label = Observable("Unified: 0 faces")
    info_label = Observable("Mode: sphere")
    unified_btn_text = Observable("UNIFIED: ON")
    outer_btn_text = Observable("REMOVE HOLES: OFF")
    saved_label = Observable("Saved: (none)")
    typed_name = Observable("set_1")
    show_unified = Observable(true)
    outer_only = Observable(false)
    outer_tol = Observable(35.0)

    bottom = fig[3, 1] = GridLayout()
    rowgap!(bottom, 8)

    Label(bottom[1, 1], preview_label; fontsize = 13, color = :darkorange)
    Label(bottom[1, 2], built_label; fontsize = 13, color = :red)
    Label(bottom[1, 3], unified_label; fontsize = 13, color = :deepskyblue3)
    Label(bottom[1, 4:7], info_label; fontsize = 13, color = :blue)

    add_btn = Button(bottom[2, 1]; label = "ADD CURRENT", width = 150)
    remove_btn = Button(bottom[2, 2]; label = "REMOVE CURRENT", width = 150)
    replace_btn = Button(bottom[2, 3]; label = "REPLACE BUILT SET", width = 180)
    erase_btn = Button(bottom[2, 4]; label = "ERASE CURRENT", width = 170)
    toggle_unified_btn = Button(bottom[2, 5]; label = unified_btn_text, width = 150)
    clear_btn = Button(bottom[2, 6]; label = "CLEAR BUILT SET", width = 150)
    reset_btn = Button(bottom[2, 7]; label = "RESET SLIDERS", width = 150)

    Label(bottom[3, 1], "Name:"; fontsize = 12)
    name_box = Textbox(bottom[3, 2]; placeholder = "my_boundary", width = 220)
    save_btn = Button(bottom[3, 3]; label = "SAVE FACETSET", width = 170)
    Label(bottom[3, 4:7], saved_label; fontsize = 12, color = :purple)

    Label(bottom[4, 1], "Outer filter"; fontsize = 12)
    toggle_outer_btn = Button(bottom[4, 2]; label = outer_btn_text, width = 170)
    Label(bottom[4, 3], "Tolerance °"; fontsize = 12)
    sl_outer_tol = Slider(bottom[4, 4]; range = 0:1:90, startvalue = outer_tol[], width = 220)
    outer_info = Observable("Removes inner holes using face-normal outward test")
    Label(bottom[4, 5:7], outer_info; fontsize = 11, color = :dimgray)

    on(name_box.stored_string) do val
        if val !== nothing && val != ""
            typed_name[] = val
        end
    end

    function is_outer_face(fi, tol_deg)
        c = face_centroids[fi]
        dir = Vec3f(c[1] - cx, c[2] - cy, c[3] - cz)
        nn = norm(dir)
        nn < 1.0e-10 && return true
        dir /= nn
        return dot(face_normals[fi], dir) >= cos(deg2rad(tol_deg))
    end

    function refresh_unified_points!()
        if show_unified[]
            unified_selection[] = union_sorted(built_selection[], preview_selection[])
            unified_pts[] = build_points_from_selection(unified_selection[], pts, Fb)
            unified_mesh[] = build_mesh_from_selection(unified_selection[], pts, Fb)
        else
            unified_selection[] = Int[]
            unified_pts[] = Point3f[Point3f(NaN, NaN, NaN)]
            unified_mesh[] = GeometryBasics.Mesh(pts, Fb[1:0])
        end
        return unified_label[] = "Unified: $(length(unified_selection[])) faces"
    end

    function refresh_built_points!()
        built_pts[] = build_points_from_selection(built_selection[], pts, Fb)
        built_mesh[] = build_mesh_from_selection(built_selection[], pts, Fb)
        built_label[] = "Built set: $(length(built_selection[])) faces"
        return refresh_unified_points!()
    end

    function refresh_preview_points!()
        preview_pts[] = build_points_from_selection(preview_selection[], pts, Fb)
        preview_mesh[] = build_mesh_from_selection(preview_selection[], pts, Fb)

        preview_label[] = "Preview: $(length(preview_selection[])) faces"

        if sphere_tab_active[]
            info_label[] = "Mode: sphere"
        elseif box_tab_active[]
            info_label[] = "Mode: box"
        elseif cyl_tab_active[]
            info_label[] = "Mode: cylinder"
        elseif normal_tab_active[]
            info_label[] = "Mode: normal"
        elseif slab_tab_active[]
            info_label[] = "Mode: slab"
        else
            info_label[] = "Mode: none"
        end

        return refresh_unified_points!()
    end

    on(sl_outer_tol.value) do v
        outer_tol[] = Float64(v)
        outer_only[] && update_all!()
    end

    on(add_btn.clicks) do _
        built_selection[] = union_sorted(built_selection[], preview_selection[])
        refresh_built_points!()
        info_label[] = "Added preview to built set"
    end

    on(remove_btn.clicks) do _
        built_selection[] = setdiff_sorted(built_selection[], preview_selection[])
        refresh_built_points!()
        info_label[] = "Removed preview from built set"
    end

    on(replace_btn.clicks) do _
        built_selection[] = sort!(copy(preview_selection[]))
        refresh_built_points!()
        info_label[] = "Built set replaced with preview"
    end

    on(erase_btn.clicks) do _
        built_selection[] = setdiff_sorted(built_selection[], preview_selection[])
        refresh_built_points!()
        info_label[] = "Erased current preview from built set"
    end

    on(toggle_unified_btn.clicks) do _
        show_unified[] = !show_unified[]
        unified_btn_text[] = show_unified[] ? "UNIFIED: ON" : "UNIFIED: OFF"
        refresh_unified_points!()
        info_label[] = show_unified[] ? "Unified view enabled" : "Unified view hidden"
    end

    on(clear_btn.clicks) do _
        built_selection[] = Int[]
        refresh_built_points!()
        info_label[] = "Built set cleared"
    end

    on(toggle_outer_btn.clicks) do _
        outer_only[] = !outer_only[]
        outer_btn_text[] = outer_only[] ? "REMOVE HOLES: ON" : "REMOVE HOLES: OFF"
        info_label[] = outer_only[] ? "Hole-removal filter enabled" : "Hole-removal filter disabled"
        update_all!()
    end

    on(save_btn.clicks) do _
        sel_idx = built_selection[]
        if isempty(sel_idx)
            info_label[] = "Built set is empty. Use ADD CURRENT first."
            return
        end

        name = String(strip(String(name_box.displayed_string[])))
        isempty(name) && (name = String(typed_name[]))
        typed_name[] = name

        facets = Ferrite.FacetIndex[]
        missed = 0

        for fi in sel_idx
            fi_idx = fb_to_facetindex(fi)
            if fi_idx !== nothing
                push!(facets, fi_idx)
            else
                missed += 1
            end
        end

        if isempty(facets)
            info_label[] = "Could not map any faces to FacetIndex! ($missed missed)"
            return
        end

        if haskey(grid.facetsets, name)
            println("Overwriting existing facetset '$name'")
        end

        missed > 0 && println("Warning: $missed faces could not be mapped to FacetIndex")
        addfacetset!(grid, name, Set(facets))
        info_label[] = "Saved '$name': $(length(facets)) facets"
        println("Saved '$name': $(length(facets)) facets")
        saved_label[] = "Saved: " * join(sort(collect(keys(grid.facetsets))), ", ")
    end

    on(reset_btn.clicks) do _
        set_close_to!(ssx, cx)
        set_close_to!(ssy, cy)
        set_close_to!(ssz, cz)
        set_close_to!(ssr, max_radius / 4)
        set_close_to!(sszt, max_radius / 4)
        set_close_to!(sszb, max_radius / 4)

        set_close_to!(sxmin, xmin)
        set_close_to!(sxmax, xmax)
        set_close_to!(symin, ymin)
        set_close_to!(symax, ymax)
        set_close_to!(szmin, zmin)
        set_close_to!(szmax, zmax)
        box_xmin_obs[] = xmin
        box_xmax_obs[] = xmax
        box_ymin_obs[] = ymin
        box_ymax_obs[] = ymax
        box_zmin_obs[] = zmin
        box_zmax_obs[] = zmax

        set_close_to!(scx, cx)
        set_close_to!(scy, cy)
        set_close_to!(scz, cz)
        set_close_to!(scr, max_radius / 4)
        set_close_to!(sch, max_radius / 4)
        cyl_axis[] = :z

        set_close_to!(spx, cx)
        set_close_to!(spy, cy)
        set_close_to!(spz, cz)
        plane_normal[] = Vec3f(0, 0, 1)

        set_close_to!(slx, cx)
        set_close_to!(sly, cy)
        set_close_to!(slz, cz)
        set_close_to!(slh, max_radius / 4)
        slab_axis[] = :z

        outer_tol[] = 35.0
        set_close_to!(sl_outer_tol, outer_tol[])
        outer_only[] = false
        outer_btn_text[] = "REMOVE HOLES: OFF"

        update_sphere!()
        update_box!()
        update_cylinder!()
        update_plane!()
        update_slab!()
        update_all!()
    end

    ###############################################
    function update_all!()
        if sphere_tab_active[]
            preview_face_color[] = (:dodgerblue, 0.6)
        elseif box_tab_active[]
            preview_face_color[] = (:red, 0.6)
        elseif cyl_tab_active[]
            preview_face_color[] = (:green, 0.6)
        elseif normal_tab_active[]
            preview_face_color[] = (:purple, 0.6)
        elseif slab_tab_active[]
            preview_face_color[] = (:gold, 0.6)
        end

        sel_idx = Int[]

        if sphere_tab_active[]
            scxv = ssx.value[]
            scyv = ssy.value[]
            sczv = ssz.value[]
            srv = ssr.value[]
            sztv = sszt.value[]
            szbv = sszb.value[]

            for i in 1:n_bfaces
                ok = true
                for n in face_node_ids(Fb[i])
                    v = pts_f64[n]
                    dz_ = v[3] - sczv
                    szv = dz_ >= 0 ? sztv : szbv

                    if szv < 1.0e-12 || srv < 1.0e-12
                        ok = false
                        break
                    end

                    if ((v[1] - scxv) / srv)^2 + ((v[2] - scyv) / srv)^2 + (dz_ / szv)^2 > 1.0
                        ok = false
                        break
                    end
                end
                ok && push!(sel_idx, i)
            end

        elseif box_tab_active[]
            bxn = box_xmin_obs[]
            bxx = box_xmax_obs[]
            byn = box_ymin_obs[]
            byx = box_ymax_obs[]
            bzn = box_zmin_obs[]
            bzx = box_zmax_obs[]

            for i in 1:n_bfaces
                ok = true
                for n in face_node_ids(Fb[i])
                    v = pts_f64[n]
                    if !(bxn <= v[1] <= bxx && byn <= v[2] <= byx && bzn <= v[3] <= bzx)
                        ok = false
                        break
                    end
                end
                ok && push!(sel_idx, i)
            end

        elseif cyl_tab_active[]
            ccx = scx.value[]
            ccy = scy.value[]
            ccz = scz.value[]
            cr = scr.value[]
            ch = sch.value[]
            ax_ = cyl_axis[]

            for i in 1:n_bfaces
                ok = true
                for n in face_node_ids(Fb[i])
                    v = pts_f64[n]

                    if ax_ == :z
                        axial = v[3] - ccz
                        r2 = (v[1] - ccx)^2 + (v[2] - ccy)^2
                    elseif ax_ == :x
                        axial = v[1] - ccx
                        r2 = (v[2] - ccy)^2 + (v[3] - ccz)^2
                    else
                        axial = v[2] - ccy
                        r2 = (v[1] - ccx)^2 + (v[3] - ccz)^2
                    end

                    if abs(axial) > ch || sqrt(r2) > cr
                        ok = false
                        break
                    end
                end
                ok && push!(sel_idx, i)
            end

        elseif normal_tab_active[]
            n = plane_normal[]
            nn = norm(n)

            if nn > 1.0e-12
                d = n / nn
                cos_tol = cos(deg2rad(20.0))

                for i in 1:n_bfaces
                    if dot(face_normals[i], d) >= cos_tol
                        push!(sel_idx, i)
                    end
                end
            end

        elseif slab_tab_active[]
            ccx = slx.value[]
            ccy = sly.value[]
            ccz = slz.value[]
            hh = slh.value[]
            ax_ = slab_axis[]

            for i in 1:n_bfaces
                ok = true
                for n in face_node_ids(Fb[i])
                    v = pts_f64[n]

                    dist = if ax_ == :x
                        abs(v[1] - ccx)
                    elseif ax_ == :y
                        abs(v[2] - ccy)
                    else
                        abs(v[3] - ccz)
                    end

                    if dist > hh
                        ok = false
                        break
                    end
                end
                ok && push!(sel_idx, i)
            end
        end

        if outer_only[] && !slab_tab_active[]
            tol = outer_tol[]
            sel_idx = [fi for fi in sel_idx if is_outer_face(fi, tol)]
        end

        preview_selection[] = sel_idx
        return refresh_preview_points!()
    end

    function deactivate_all!()
        sphere_tab_active[] = false
        box_tab_active[] = false
        cyl_tab_active[] = false
        normal_tab_active[] = false
        slab_tab_active[] = false

        for p in sphere_plots
            p.visible = false
        end
        p_box.visible = false
        for p in cyl_plots
            p.visible = false
        end
        for p in plane_plots
            p.visible = false
        end
        for p in slab_plots
            p.visible = false
        end

        toggle_popup!(popup_sphere, false, fig_sphere)
        toggle_popup!(popup_box, false, fig_box)
        toggle_popup!(popup_cyl, false, fig_cyl)
        toggle_popup!(popup_plane, false, fig_plane)
        toggle_popup!(popup_slab, false, fig_slab)

        return Base.invokelatest(update_all!)
    end

    for s in sg_sphere.sliders
        on(s.value) do _
            Base.invokelatest(update_sphere!)
            Base.invokelatest(update_all!)
        end
    end

    for s in sg_box.sliders
        on(s.value) do _
            box_xmin_obs[] = min(sxmin.value[], sxmax.value[])
            box_xmax_obs[] = max(sxmin.value[], sxmax.value[])
            box_ymin_obs[] = min(symin.value[], symax.value[])
            box_ymax_obs[] = max(symin.value[], symax.value[])
            box_zmin_obs[] = min(szmin.value[], szmax.value[])
            box_zmax_obs[] = max(szmin.value[], szmax.value[])
            Base.invokelatest(update_box!)
            Base.invokelatest(update_all!)
        end
    end

    for s in sg_cyl.sliders
        on(s.value) do _
            Base.invokelatest(update_cylinder!)
            Base.invokelatest(update_all!)
        end
    end

    for s in sg_plane.sliders
        on(s.value) do _
            Base.invokelatest(update_plane!)
            Base.invokelatest(update_all!)
        end
    end

    for s in sg_slab.sliders
        on(s.value) do _
            Base.invokelatest(update_slab!)
            Base.invokelatest(update_all!)
        end
    end

    on(btn_cx.clicks) do _
        cyl_axis[] = :x
        Base.invokelatest(update_cylinder!)
        Base.invokelatest(update_all!)
    end

    on(btn_cy.clicks) do _
        cyl_axis[] = :y
        Base.invokelatest(update_cylinder!)
        Base.invokelatest(update_all!)
    end

    on(btn_cz.clicks) do _
        cyl_axis[] = :z
        Base.invokelatest(update_cylinder!)
        Base.invokelatest(update_all!)
    end

    on(btn_px.clicks) do _
        plane_normal[] = Vec3f(1, 0, 0)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_nx.clicks) do _
        plane_normal[] = Vec3f(-1, 0, 0)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_py.clicks) do _
        plane_normal[] = Vec3f(0, 1, 0)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_ny.clicks) do _
        plane_normal[] = Vec3f(0, -1, 0)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_pz.clicks) do _
        plane_normal[] = Vec3f(0, 0, 1)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_nz.clicks) do _
        plane_normal[] = Vec3f(0, 0, -1)
        Base.invokelatest(update_plane!)
        Base.invokelatest(update_all!)
    end

    on(btn_sx.clicks) do _
        slab_axis[] = :x
        Base.invokelatest(update_slab!)
        Base.invokelatest(update_all!)
    end

    on(btn_sy.clicks) do _
        slab_axis[] = :y
        Base.invokelatest(update_slab!)
        Base.invokelatest(update_all!)
    end

    on(btn_sz.clicks) do _
        slab_axis[] = :z
        Base.invokelatest(update_slab!)
        Base.invokelatest(update_all!)
    end

    on(tab_sphere.clicks) do _
        was_active = sphere_tab_active[]
        deactivate_all!()
        if !was_active
            sphere_tab_active[] = true
            for p in sphere_plots
                p.visible = true
            end
            toggle_popup!(popup_sphere, true, fig_sphere)
            Base.invokelatest(update_all!)

            on(popup_sphere[].scene.events.window_open) do isopen
                if !isopen
                    sphere_tab_active[] = false
                    for p in sphere_plots
                        p.visible = false
                    end
                    Base.invokelatest(update_all!)
                    refresh_tabs!()
                end
            end
        end
        refresh_tabs!()
    end

    on(tab_box.clicks) do _
        was_active = box_tab_active[]
        deactivate_all!()
        if !was_active
            box_tab_active[] = true
            p_box.visible = true
            toggle_popup!(popup_box, true, fig_box)
            Base.invokelatest(update_all!)

            on(popup_box[].scene.events.window_open) do isopen
                if !isopen
                    box_tab_active[] = false
                    p_box.visible = false
                    Base.invokelatest(update_all!)
                    refresh_tabs!()
                end
            end
        end
        refresh_tabs!()
    end

    on(tab_cyl.clicks) do _
        was_active = cyl_tab_active[]
        deactivate_all!()
        if !was_active
            cyl_tab_active[] = true
            for p in cyl_plots
                p.visible = true
            end
            toggle_popup!(popup_cyl, true, fig_cyl)
            Base.invokelatest(update_all!)

            on(popup_cyl[].scene.events.window_open) do isopen
                if !isopen
                    cyl_tab_active[] = false
                    for p in cyl_plots
                        p.visible = false
                    end
                    Base.invokelatest(update_all!)
                    refresh_tabs!()
                end
            end
        end
        refresh_tabs!()
    end

    on(tab_normal.clicks) do _
        was_active = normal_tab_active[]
        deactivate_all!()
        if !was_active
            normal_tab_active[] = true
            for p in plane_plots
                p.visible = true
            end
            toggle_popup!(popup_plane, true, fig_plane)
            Base.invokelatest(update_all!)

            on(popup_plane[].scene.events.window_open) do isopen
                if !isopen
                    normal_tab_active[] = false
                    for p in plane_plots
                        p.visible = false
                    end
                    Base.invokelatest(update_all!)
                    refresh_tabs!()
                end
            end
        end
        refresh_tabs!()
    end

    on(tab_slab.clicks) do _
        was_active = slab_tab_active[]
        deactivate_all!()
        if !was_active
            slab_tab_active[] = true
            for p in slab_plots
                p.visible = true
            end
            toggle_popup!(popup_slab, true, fig_slab)
            Base.invokelatest(update_all!)

            on(popup_slab[].scene.events.window_open) do isopen
                if !isopen
                    slab_tab_active[] = false
                    for p in slab_plots
                        p.visible = false
                    end
                    Base.invokelatest(update_all!)
                    refresh_tabs!()
                end
            end
        end
        refresh_tabs!()
    end

    #########################################################################

    colsize!(fig.layout, 1, 900)

    refresh_tabs!()
    refresh_built_points!()
    update_all!()
    return fig
end
