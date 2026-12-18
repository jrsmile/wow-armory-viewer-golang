package com.jrsmile.armory;

import org.libsdl.app.SDLActivity;

public class ArmoryActivity extends SDLActivity {
    @Override
    protected String[] getLibraries() {
        return new String[] { "SDL2", "main" };
    }
}
