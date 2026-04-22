function show_plane!(plane_lines, normal_pts, px, py, pz, nvec, xmin, xmax, ymin, ymax, zmin, zmax)
    n = Vec3f(nvec)
    nn = norm(n)
    if nn < 1.0e-10
        plane_lines[] = [Point3f(NaN, NaN, NaN)]
        normal_pts[] = Point3f[Point3f(NaN, NaN, NaN), Point3f(NaN, NaN, NaN)]
        return
    end
    n /= nn

    p = Point3f(px, py, pz)

    # build an orthonormal basis (u, v) for the plane
    ref = abs(n[1]) < 0.9 ? Vec3f(1, 0, 0) : Vec3f(0, 1, 0)
    u = normalize(cross(n, ref))
    v = normalize(cross(n, u))

    # large enough preview rectangle
    L = 0.7 * sqrt((xmax - xmin)^2 + (ymax - ymin)^2 + (zmax - zmin)^2)

    q1 = Point3f(p + L * (-u - v))
    q2 = Point3f(p + L * (u - v))
    q3 = Point3f(p + L * (u + v))
    q4 = Point3f(p + L * (-u + v))

    plane_lines[] = Point3f[q1, q2, q3, q4, q1]
    return normal_pts[] = Point3f[p, Point3f(p + 0.35L * n)]
end
