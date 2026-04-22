function show_slab!(slab_p1, slab_p2, slab_side, ccx, ccy, ccz, h, axis, xmin, xmax, ymin, ymax, zmin, zmax)
    nan = Point3f(NaN, NaN, NaN)

    if axis == :x
        x0 = clamp(ccx - h, xmin, xmax)
        x1 = clamp(ccx + h, xmin, xmax)

        r0 = [
            Point3f(x0, ymin, zmin), Point3f(x0, ymax, zmin),
            Point3f(x0, ymax, zmax), Point3f(x0, ymin, zmax),
            Point3f(x0, ymin, zmin),
        ]
        r1 = [
            Point3f(x1, ymin, zmin), Point3f(x1, ymax, zmin),
            Point3f(x1, ymax, zmax), Point3f(x1, ymin, zmax),
            Point3f(x1, ymin, zmin),
        ]

        sides = Point3f[
            Point3f(x0, ymin, zmin), Point3f(x1, ymin, zmin), nan,
            Point3f(x0, ymax, zmin), Point3f(x1, ymax, zmin), nan,
            Point3f(x0, ymax, zmax), Point3f(x1, ymax, zmax), nan,
            Point3f(x0, ymin, zmax), Point3f(x1, ymin, zmax), nan,
        ]

    elseif axis == :y
        y0 = clamp(ccy - h, ymin, ymax)
        y1 = clamp(ccy + h, ymin, ymax)

        r0 = [
            Point3f(xmin, y0, zmin), Point3f(xmax, y0, zmin),
            Point3f(xmax, y0, zmax), Point3f(xmin, y0, zmax),
            Point3f(xmin, y0, zmin),
        ]
        r1 = [
            Point3f(xmin, y1, zmin), Point3f(xmax, y1, zmin),
            Point3f(xmax, y1, zmax), Point3f(xmin, y1, zmax),
            Point3f(xmin, y1, zmin),
        ]

        sides = Point3f[
            Point3f(xmin, y0, zmin), Point3f(xmin, y1, zmin), nan,
            Point3f(xmax, y0, zmin), Point3f(xmax, y1, zmin), nan,
            Point3f(xmax, y0, zmax), Point3f(xmax, y1, zmax), nan,
            Point3f(xmin, y0, zmax), Point3f(xmin, y1, zmax), nan,
        ]

    else
        z0 = clamp(ccz - h, zmin, zmax)
        z1 = clamp(ccz + h, zmin, zmax)

        r0 = [
            Point3f(xmin, ymin, z0), Point3f(xmax, ymin, z0),
            Point3f(xmax, ymax, z0), Point3f(xmin, ymax, z0),
            Point3f(xmin, ymin, z0),
        ]
        r1 = [
            Point3f(xmin, ymin, z1), Point3f(xmax, ymin, z1),
            Point3f(xmax, ymax, z1), Point3f(xmin, ymax, z1),
            Point3f(xmin, ymin, z1),
        ]

        sides = Point3f[
            Point3f(xmin, ymin, z0), Point3f(xmin, ymin, z1), nan,
            Point3f(xmax, ymin, z0), Point3f(xmax, ymin, z1), nan,
            Point3f(xmax, ymax, z0), Point3f(xmax, ymax, z1), nan,
            Point3f(xmin, ymax, z0), Point3f(xmin, ymax, z1), nan,
        ]
    end

    slab_p1[] = r0
    slab_p2[] = r1
    return slab_side[] = sides
end
