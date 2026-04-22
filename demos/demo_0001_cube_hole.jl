using Comodo
using Comodo.GLMakie
using Comodo.GeometryBasics
using FerriteBoundaryUI
using GeoPUPM
using ComodoFerrite
using Geogram, FileIO, Comodo.Statistics

GLMakie.closeall()
fileName_mesh = joinpath(GeoUPM_dir(), "assets", "stl", "cube_hole.stl")

M_pr = load(fileName_mesh)
F_pr = tofaces(GeometryBasics.faces(M_pr))
V_pr = topoints(GeometryBasics.coordinates(M_pr))
F_pr, V_pr, _, _ = mergevertices(F_pr, V_pr)

nb_pts = 2000
F_pr, V_pr = ggremesh(
    F_pr, V_pr;
    nb_pts = nb_pts, remesh_anisotropy = 3.0,
    remesh_gradation = 0.1, pre_max_hole_area = 0,
    pre_max_hole_edges = 0, post_max_hole_area = 0,
    quiet = 0, suppress = true
)

## Generate tet mesh for the full prostate after re-meshing
D = edgelengths(F_pr, V_pr)
vol = mean(D)^3 / (6.0 * sqrt(2.0))
#stringOpt = "paAq1.0YQ"

E, V, CE, Fb, Cb = tetgenmesh(F_pr, V_pr; region_vol = [vol])
F = element2faces(E)
grid = ComodoToFerrite(E, V)
interactive_boundary_selector!(grid, Fb, V)

#@info "keys" keys(grid.facetsets)
