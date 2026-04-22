"""
    this function opens the popup window if state in checkbox is true and closes it if state in
    checkbox is false. 
popup_ref: the popup window (screen) 
Ref: is a box that holds a value.
"""
function toggle_popup!(popup_ref, state, figpopup)
    return if state
        if popup_ref[] === nothing
            popup_ref[] = display(GLMakie.Screen(), figpopup)
        end
    else
        if popup_ref[] !== nothing
            GLMakie.close(popup_ref[])
            popup_ref[] = nothing
        end
    end
end
