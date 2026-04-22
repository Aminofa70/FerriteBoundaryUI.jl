function vertical_circle_xz(cx, cy, cz, rxy, z_top, z_bottom, circle_t)
    z_radius(s) = s >= 0 ? z_top : z_bottom
    return [
        begin
                s = sin(t)
                Point3f(cx + rxy * cos(t), cy, cz + z_radius(s) * s)
            end
            for t in circle_t
    ]
end

function vertical_circle_yz(cx, cy, cz, rxy, z_top, z_bottom, circle_t)
    z_radius(s) = s >= 0 ? z_top : z_bottom
    return [
        begin
                s = sin(t)
                Point3f(cx, cy + rxy * cos(t), cz + z_radius(s) * s)
            end
            for t in circle_t
    ]
end

function show_sphere!(
        xy_pts, xz_pts, yz_pts, center_sph,
        cx, cy, cz, rxy, z_top, z_bottom, circle_t
    )

    xy_pts[] = [
        Point3f(cx + rxy * cos(t), cy + rxy * sin(t), cz)
            for t in circle_t
    ]

    xz_pts[] = vertical_circle_xz(cx, cy, cz, rxy, z_top, z_bottom, circle_t)
    yz_pts[] = vertical_circle_yz(cx, cy, cz, rxy, z_top, z_bottom, circle_t)

    return center_sph[] = [Point3f(cx, cy, cz)]
end
