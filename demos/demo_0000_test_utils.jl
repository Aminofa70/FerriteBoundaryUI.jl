using Comodo
using Comodo.GLMakie
using Comodo.GeometryBasics
using Comodo.Statistics
using FerriteBoundaryUI
using LinearAlgebra
using ComodoFerrite

GLMakie.closeall()
pointSpacing = 0.5
boxDim = [2.5, 3.1, 4.0]
boxEl = ceil.(Int, boxDim ./ pointSpacing)

E, V, F, Fb, CFb_type = hexbox(boxDim, boxEl)

grid = ComodoToFerrite(E, V)

interactive_boundary_selector!(grid, Fb, V)
#@info "keys" keys(grid.facetsets)
