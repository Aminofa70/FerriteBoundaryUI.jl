function show_cylinder!(cyl_top, cyl_bot, cyl_side, ccx, ccy, ccz, cr, ch, axis)
    circle_t = range(0, 2pi, length = 80)

    if axis == :z
        u = Vec3f(1, 0, 0)
        v = Vec3f(0, 1, 0)
        a = Vec3f(0, 0, 1)
    elseif axis == :x
        u = Vec3f(0, 1, 0)
        v = Vec3f(0, 0, 1)
        a = Vec3f(1, 0, 0)
    else
        u = Vec3f(1, 0, 0)
        v = Vec3f(0, 0, 1)
        a = Vec3f(0, 1, 0)
    end

    c = Point3f(ccx, ccy, ccz)
    c0 = c - ch * a
    c1 = c + ch * a

    cyl_top[] = [Point3f(c1 + cr * (cos(t) * u + sin(t) * v)) for t in circle_t]
    cyl_bot[] = [Point3f(c0 + cr * (cos(t) * u + sin(t) * v)) for t in circle_t]

    nan = Point3f(NaN, NaN, NaN)
    sides = Point3f[]
    for t in range(0, 2pi, length = 5)[1:4]
        append!(
            sides, [
                Point3f(c0 + cr * (cos(t) * u + sin(t) * v)),
                Point3f(c1 + cr * (cos(t) * u + sin(t) * v)),
                nan,
            ]
        )
    end
    return cyl_side[] = sides
end
