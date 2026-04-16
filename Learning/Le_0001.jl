using GLMakie

#=
how to plot an interactive plot in Julia using GLMakie 
main functions are
Observable(x)  creates a reactive variable (can change and trigger updates)
@lift(...)  creates a dependent value that updates automatically when observables change
Slider(...)  creates a UI control that outputs a changing value
connect!(a, b)  makes a follow b (links variables)
Label(...)  displays text (can be reactive)

in the slider we store the values for changing the parameters 
=#


α = Observable(0.0)
ω = Observable(0.0)

mysin(a, w, t) = @. a * sin(w * t)

t = LinRange(0, 10, 500)
y1 = @lift(mysin($α, $ω, t))

### figure_padding : add empty space (margin) around the inside edges of the figure
fig = Figure(size = (900, 600), figure_padding = 70)
ax = Axis(fig[1, 1])

color1 = :steelblue3
color1a = :midnightblue
color2 = :orange
color2a = :firebrick4

Label(fig[2, 1, Left()], L"\alpha")
sl_x = Slider(fig[2, 1], range = 0.0:0.01:1,   color_active_dimmed = color1a, color_active = color1)

Label(fig[1, 2, Bottom()], L"\omega")
sl_y = Slider(fig[1, 2], range = 0.0:0.0134:5,   horizontal = false,  color_active_dimmed = color2a, color_active = color2)

val_label_1 = Label(fig[2, 2],@lift(string(round($(sl_x.value), digits=1))))
val_label_2 = Label(fig[1, 2, Top()],@lift(string(round($(sl_y.value), digits=1))))
# connect!(α, sl_x.value)
on(sl_x.value) do v
    α[] = v
end
connect!(ω, sl_y.value)

lines!(ax, t, y1)

fig