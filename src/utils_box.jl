function show_box!(box_lines, x0, x1, y0, y1, z0, z1)
    nan = Point3f(NaN, NaN, NaN)
    return box_lines[] = [
        Point3f(x0, y0, z0), Point3f(x1, y0, z0), nan,
        Point3f(x1, y0, z0), Point3f(x1, y1, z0), nan,
        Point3f(x1, y1, z0), Point3f(x0, y1, z0), nan,
        Point3f(x0, y1, z0), Point3f(x0, y0, z0), nan,

        Point3f(x0, y0, z1), Point3f(x1, y0, z1), nan,
        Point3f(x1, y0, z1), Point3f(x1, y1, z1), nan,
        Point3f(x1, y1, z1), Point3f(x0, y1, z1), nan,
        Point3f(x0, y1, z1), Point3f(x0, y0, z1), nan,

        Point3f(x0, y0, z0), Point3f(x0, y0, z1), nan,
        Point3f(x1, y0, z0), Point3f(x1, y0, z1), nan,
        Point3f(x1, y1, z0), Point3f(x1, y1, z1), nan,
        Point3f(x0, y1, z0), Point3f(x0, y1, z1), nan,
    ]
end
