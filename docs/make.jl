using FerriteBoundaryUI
using Documenter

DocMeta.setdocmeta!(FerriteBoundaryUI, :DocTestSetup, :(using FerriteBoundaryUI); recursive=true)

makedocs(;
    modules=[FerriteBoundaryUI],
    authors="Aminofa70 <amin.alibakhshi@upm.es> and contributors",
    sitename="FerriteBoundaryUI.jl",
    format=Documenter.HTML(;
        canonical="https://Aminofa70.github.io/FerriteBoundaryUI.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
    ],
)

deploydocs(;
    repo="github.com/Aminofa70/FerriteBoundaryUI.jl",
    devbranch="main",
)
