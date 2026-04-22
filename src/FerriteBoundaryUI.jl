module FerriteBoundaryUI

using Ferrite: FacetIndex


using GLMakie
using GeometryBasics
using LinearAlgebra
using Ferrite
using Comodo

export toggle_popup!
include("utils_popup.jl")

export vertical_circle_xz
export vertical_circle_yz
export show_sphere!
include("utils_sphere.jl")

export show_box!
include("utils_box.jl")

export show_cylinder!
include("utils_cylinder.jl")
export toggle_popup!


export show_slab!
include("utils_slab.jl")


export show_plane!
include("utils_plane.jl")


export interactive_boundary_selector!
include("functions.jl")

end
