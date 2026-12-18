# Force the FNA3D renderer to native Metal on Apple/iOS (SDL_GPU backend).
# 1. FNA3D.c: when no driver hint is supplied, default to "Metal" so FNA3D aliases it to
#    the SDLGPU driver with SDL_HINT_GPU_DRIVER=metal, even without FNA3D_FORCE_DRIVER.
# 2. FNA3D_Driver_SDL.c: log the native SDL_GPU driver and refuse anything other than
#    Metal on Apple platforms (guarantees the FNA renderer is Metal, never GL/Vulkan).

if(NOT DEFINED FNA3D_DIR)
    message(FATAL_ERROR "PatchFna3dIos: FNA3D_DIR is not set")
endif()

set(FNA3D_FILE "${FNA3D_DIR}/src/FNA3D.c")
set(SDL_DRIVER_FILE "${FNA3D_DIR}/src/FNA3D_Driver_SDL.c")

if(NOT EXISTS "${FNA3D_FILE}")
    message(FATAL_ERROR "PatchFna3dIos: ${FNA3D_FILE} not found")
endif()
if(NOT EXISTS "${SDL_DRIVER_FILE}")
    message(FATAL_ERROR "PatchFna3dIos: ${SDL_DRIVER_FILE} not found")
endif()

# --- 1. FNA3D.c: Metal is the default FNA3D driver on Apple/iOS -------------------
file(READ "${FNA3D_FILE}" FNA3D_CONTENT)
string(FIND "${FNA3D_CONTENT}" "TML_IOS_METAL_DEFAULT" FNA3D_PATCHED)
if(FNA3D_PATCHED EQUAL -1)
    set(FNA3D_ANCHOR [=[	/* Also check environment variable if SDL hint is not set */
	if (hint == NULL)
	{
		hint = SDL_getenv("FNA3D_FORCE_DRIVER");
	}
]=])
    string(FIND "${FNA3D_CONTENT}" "${FNA3D_ANCHOR}" FNA3D_POS)
    if(FNA3D_POS EQUAL -1)
        message(FATAL_ERROR "PatchFna3dIos: FNA3D_FORCE_DRIVER hint anchor not found in ${FNA3D_FILE}")
    endif()
    set(FNA3D_PATCH [=[	/* Also check environment variable if SDL hint is not set */
	if (hint == NULL)
	{
		hint = SDL_getenv("FNA3D_FORCE_DRIVER");
	}

	/* TML_IOS_METAL_DEFAULT: Metal (via SDL_GPU) is the only supported FNA3D renderer
	 * on Apple/iOS. Always default to it so the FNA renderer is Metal even when no
	 * FNA3D_FORCE_DRIVER hint/environment variable was provided.
	 */
#if defined(USE_SDL3) && defined(__APPLE__)
	if (hint == NULL || *hint == '\0')
	{
		hint = "Metal";
	}
#endif
]=])
    string(REPLACE "${FNA3D_ANCHOR}" "${FNA3D_PATCH}" FNA3D_CONTENT "${FNA3D_CONTENT}")
    file(WRITE "${FNA3D_FILE}" "${FNA3D_CONTENT}")
    message(STATUS "Patched FNA3D.c: default FNA3D driver is Metal on Apple/iOS")
endif()

# --- 2. FNA3D_Driver_SDL.c: verify & log the native Metal SDL_GPU driver ----------
file(READ "${SDL_DRIVER_FILE}" SDL_DRIVER_CONTENT)
string(FIND "${SDL_DRIVER_CONTENT}" "TML_IOS_METAL_DRIVER" SDL_DRIVER_PATCHED)
if(SDL_DRIVER_PATCHED EQUAL -1)
    set(SDL_DRIVER_ANCHOR [=[	props = SDLGPU_INTERNAL_FillProperties(debugMode);
	device = SDL_CreateGPUDeviceWithProperties(props);
	SDL_DestroyProperties(props);

	if (device == NULL)
	{
		FNA3D_LogError("Failed to create SDLGPU device: %s", SDL_GetError());
		return NULL;
	}
]=])
    string(FIND "${SDL_DRIVER_CONTENT}" "${SDL_DRIVER_ANCHOR}" SDL_DRIVER_POS)
    if(SDL_DRIVER_POS EQUAL -1)
        message(FATAL_ERROR "PatchFna3dIos: SDLGPU device creation anchor not found in ${SDL_DRIVER_FILE}")
    endif()
    set(SDL_DRIVER_PATCH [=[	props = SDLGPU_INTERNAL_FillProperties(debugMode);
	device = SDL_CreateGPUDeviceWithProperties(props);
	SDL_DestroyProperties(props);

	if (device == NULL)
	{
		FNA3D_LogError("Failed to create SDLGPU device: %s", SDL_GetError());
		return NULL;
	}

	/* TML_IOS_METAL_DRIVER: make sure FNA is really rendering with Metal. */
	{
		const char *gpuDriver = SDL_GetGPUDeviceDriver(device);
		FNA3D_LogInfo("SDLGPU: native renderer driver = %s", gpuDriver ? gpuDriver : "(null)");
#if defined(__APPLE__)
		if (gpuDriver == NULL || SDL_strcasecmp(gpuDriver, "metal") != 0)
		{
			FNA3D_LogError("SDLGPU: Metal is required on Apple/iOS, got %s", gpuDriver ? gpuDriver : "(null)");
			SDL_DestroyGPUDevice(device);
			return NULL;
		}
#endif
	}
]=])
    string(REPLACE "${SDL_DRIVER_ANCHOR}" "${SDL_DRIVER_PATCH}" SDL_DRIVER_CONTENT "${SDL_DRIVER_CONTENT}")
    file(WRITE "${SDL_DRIVER_FILE}" "${SDL_DRIVER_CONTENT}")
    message(STATUS "Patched FNA3D_Driver_SDL.c: verify native Metal driver on Apple/iOS")
endif()
