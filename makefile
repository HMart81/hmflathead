######## LICENSE ################################
# hmflathead GPL Source Code
# Copyright (C) 2025 Hilario Martins.
# 
# This file is part of the hmflathead GPL Source Code ("hmflathead Source Code")
# 
# hmflathead Source Code is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
# 
# hmflathead Source Code is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
# 
# You should have received a copy of the GNU General Public License
# along with hmflathead Source Code.  If not, see <http://www.gnu.org/licenses/>.
# 
# In addition, the hmflathead Source Code is also subject to certain additional terms. 
# You should have received a copy of these additional terms immediately following the terms and conditions of the GNU General Public License 
# which accompanied the hmflathead Source Code.  If not, please request a copy in writing from me at the address below.
# 
# If you have questions concerning this license or the applicable additional terms, you may contact in writing 
# Hilario Martins, Rua de Sanguinhedo 1010 4850-545 Vieira Do Minho Portugal.
# 
##########################################################################################

################################# MAKE LANGUAGE DOC #####################################
#
# Simple assignment :=
# A simple assignment expression is evaluated only once, at the very first occurrence (when is defined). 
# For example, if CC := ${GCC} ${FLAGS} during the first encounter is evaluated to gcc -W 
# then each time ${CC} occurs, it will be replaced with gcc -W.
#
# Recursive assignment =
# A Recursive assignment expression is evaluated everytime the variable is encountered in the code. 
# For example, a statement like CC = ${GCC} {FLAGS} will be evaluated only 
# when an action like ${CC} file.c is executed. 
# However, if the variable GCC is reassigned, GCC = c++, 
# then from now on ${CC} will be converted to, c++ -W, after the reassignment.
#
#######################################################################################################
#                       !!WARNING!! 
# make will not work with space based "tab" it requires real tab
# Wildcards require unix style forward slash's '/'.
# Also do not use wildcards directly on the rules itself,
# always use them through a variable, aparantly they don't always work as expected when used on a rule.
# Make sure there's no space after all '\' in ENGINE_CHILD_SOURCES :=
#######################################################################################################
#########################################################################################

$(info $(SHELL))

## Project name (exe name)
APPLICATION_RELEASE_NAME := main
APPLICATION_DEBUG_NAME := dmain
##

## Build directory
BUILD_DIR := build
BUILD_PATH := ${CURDIR}/$(BUILD_DIR)
##

## Windows stuff
MSVC_SDK_PATH := "C:\Program Files (x86)\Windows Kits\8.1\Lib\winv6.3\um\x64"
#FULL_MSVC_SDK_PATH := $(LIBRARY_ROOT_PATH)$(MSVC_SDK_PATH)
KERNEL32_LIB := $(MSVC_SDK_PATH)\kernel32.lib
USER32_LIB := $(MSVC_SDK_PATH)\user32.lib
ADVAPI32_LIB := $(MSVC_SDK_PATH)\Advapi32.lib
##

## Third party libraries
RAYLIB := raylib55\lib\raylib.lib
BOX2D := box2d\box2d.lib
RAYGUI := raygui\raygui.lib
TSOD_FLAG := tsoding\flaglib\flaglib.lib
TSOD_SHLEX := tsoding\shlex\shlex.lib
TRACY := tracy\TracyClient.lib
MICROUI := microui\microui.lib
WREN := wren\wren_d.lib
#ANGELSCRIPT := angelscript\angelscript_c.lib
MUJS := mujs\mujslib.lib
LUA := lua\LuaLib.lib
UMKA := umka\libumka.lib
PLMPEG := plmpeg\plmpeg_d.lib
SQLITE3 := sqlite3\sqlite3.lib
## Library Dependencies ##
LIBS=\
	-l $(RAYLIB)\
	-l $(BOX2D)\
	-l $(RAYGUI)\
	-l $(MICROUI)\
	-l $(TSOD_FLAG)\
	-l $(TSOD_SHLEX)\
	-l $(SQLITE3)\
	-l $(PLMPEG)
#	-l $(TRACY)\
#-l kernel32.lib
###############
# Define scripting language to use
SCRIPT_LANG ?= umka
##
LIBRARY_ROOT_PATH := .\thirdparty\include\libs\\
LINKER_SEARCH_PATHS := -L $(LIBRARY_ROOT_PATH)

ifeq ($(filter umka,$(SCRIPT_LANG)),umka)
#LINKED_LIBRARIES := -l $(RAYLIB) -l $(BOX2D) -l kernel32.lib -z $(RAYGUI) -l $(MICROUI) -l $(UMKA) -l $(TSOD_FLAG) -l $(TRACY) -l $(PLMPEG)
LINKED_LIBRARIES := $(LIBS) -l $(UMKA) -l $(USER32_LIB) -l $(ADVAPI32_LIB)
else
ifeq ($(filter wren,$(SCRIPT_LANG)),wren)
LINKED_LIBRARIES := $(LIBS) -l $(WREN)
else
ifeq ($(filter mujs,$(SCRIPT_LANG)),mujs)
LINKED_LIBRARIES := $(LIBS) -l $(MUJS)
else
LINKED_LIBRARIES := $(LIBS) -l $(LUA)
endif
endif
endif

#ifeq ($(filter mujs,$(SCRIPT_LANG)),mujs)
#LINKED_LIBRARIES := -l $(RAYLIB) -l $(BOX2D) -l kernel32.lib -z $(RAYGUI) -l $(MICROUI) -l $(MUJS) -l $(TSOD_FLAG) -l $(TRACY)
#else
#LINKED_LIBRARIES := -l $(RAYLIB) -l $(BOX2D) -l kernel32.lib -z $(RAYGUI) -l $(MICROUI) -l $(WREN) -l $(LUA) -l $(MUJS) -l $(TSOD_FLAG) -l $(TRACY)
#endif
#LINKED_LIBRARIES := -l $(RAYLIB) -l $(BOX2D) -l kernel32.lib -l $(RAYGUI) -l $(TRACY) -l $(ANGELSCRIPT)
##



############################## Source code  #####################################
ENGINE_FOLDER := engine/
GAME_FOLDER   := game/
ENGINE_ROOT_SOURCES := $(wildcard $(ENGINE_FOLDER)*.c3 $(ENGINE_FOLDER)*.c3i)
GAME_ROOT_SOURCES := $(wildcard $(GAME_FOLDER)*.c3 $(GAME_FOLDER)*.c3i)
ENGINE_CHILD_SOURCES := \
	$(ENGINE_FOLDER)$(wildcard containers/*.c3 containers/*.c3i) \
	$(ENGINE_FOLDER)$(wildcard thirdparty/*.c3 thirdparty/*.c3i) \
	$(ENGINE_FOLDER)$(wildcard xml/*.c3 xml/*.c3i)
#################################################################################

OBJS_TO_CLEAN := $(wildcard $(BUILD_PATH)/temp/*.obj)
LIBS_TO_CLEAN := $(wildcard $(BUILD_PATH)/*.lib)
PDBS_TO_CLEAN := $(wildcard $(BUILD_PATH)/*.pdb)
EXES_TO_CLEAN := $(wildcard $(BUILD_PATH)/*.exe)

# arguments to set at game start
DEBUG_GAME_ARGUMENTS := +developer +r_fullscreen 2 +editor +r_mode 15 +skip_intro 0
RELEASE_GAME_ARGUMENTS := +r_fullscreen 1 +r_mode 23

# in c3 you need to use $feat "in newer compilers" to check for this features 
# C3 $defined() doesn't work for this...
# example usage in c3 code:  $feat(_GUI_MICROUI)
FEATURES :=\
	-D _VMEM_TEMP\
	-D _GUI_MICROUI\
	-D _BACKEND_RAYLIB\
	-D _TSODING_SHLEX\
	-D _VIDEO_PLAYBACK
#   -D _PHYSICS_BOX2D\
#	-D _GUI_RGUI\

ifeq ($(SCRIPT_LANG), umka)
DEBUG_DEFINES := -D _DEBUG $(FEATURES) -D _SCRIPTSYS_UMKA
else
ifeq ($(SCRIPT_LANG), wren)
DEBUG_DEFINES := -D _DEBUG $(FEATURES) -D _SCRIPTSYS_WREN
else
ifeq ($(SCRIPT_LANG), mujs)
DEBUG_DEFINES := -D _DEBUG $(FEATURES) -D _SCRIPTSYS_MUJS
else
DEBUG_DEFINES := -D _DEBUG $(FEATURES) -D _SCRIPTSYS_LUA
endif
endif
endif
#-D _PROFILE
########## available script engines ##########
#-D _SCRIPTSYS_WREN
#-D _SCRIPTSYS_MUJS
#-D _SCRIPTSYS_LUA
#-D _SCRIPTSYS_ANGEL (not working yet)
################################################

RELEASE_DEFINES := -D _RELEASE $(FEATURES) -D _SCRIPTSYS_UMKA

# compiler to use, right now there's only one, c3c
CC := c3c.exe

# common compiler flags/options
CFLAGS := --target windows-x64 --threads 8 --wincrt=dynamic --output-dir $(BUILD_PATH) --warn-deprecation=no

# release
comand_release_compile := $(CC) -O3 $(CFLAGS) $(RELEASE_DEFINES) $(LINKER_SEARCH_PATHS) $(LINKED_LIBRARIES) -o $(APPLICATION_RELEASE_NAME) compile $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
# debug
comand_debug_compile := $(CC) -O0 $(CFLAGS) -vv $(DEBUG_DEFINES) $(LINKER_SEARCH_PATHS) $(LINKED_LIBRARIES) -o $(APPLICATION_DEBUG_NAME) compile $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
#
comand_release_run := cd ${CURDIR}/build/ & start $(APPLICATION_RELEASE_NAME).exe $(RELEASE_GAME_ARGUMENTS)
comand_debug_run := cd ${CURDIR}/build/ & start $(APPLICATION_DEBUG_NAME).exe $(DEBUG_GAME_ARGUMENTS)

################################### LOGGING #########################################################
# uncoment one of them in case you need error log, warning or just info log, 
# to see what comand was run.

#$(error   $(comand_release_compile) )
#$(error   $(comand_debug_compile) )
#$(warning cmd is $(comand_release_compile) )
#$(warning cmd is $(comand_debug_compile) )
#$(info    cmd is $(comand_release_compile) )
#$(info    cmd is $(comand_debug_compile) )
#####################################################################################################

################################### NOTE ############################################################
#######  rules work like this:
# 
#     target (exe, dll, lib, etc) : depends on certain files (if they change recompile)
#	  		and calls this cmd
######
# the "all" rule is required to force rules "buildtype(name)" to be the only rules that run
# when calling "make" with no parameters in the console, otherwise make will run the rules automatically 
# from top to bottom and so, run clean rule first and it will break everything, if there's nothing to clean 
# at clean time, if that happens make will error out and stop, and no other rules will be done.
# Right now you need to explicitly run the clean rule in the console by doing "make clean".
####################################################################################################

#################################### RULES ###################################################

# rule run when inputing "make" alone in the console
#all: debug release release($(APPLICATION_RELEASE_NAME)) debug($(APPLICATION_DEBUG_NAME))
all: debug release

clean: func_clean

func_clean:
	cmd /c clean.sh
 
# main rule to make the executable
release($(APPLICATION_RELEASE_NAME)) : $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
	$(info   work_dir ${CURDIR} )
	$(comand_release_compile)
	$(comand_release_run)

debug($(APPLICATION_DEBUG_NAME)) : $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
	$(info   work_dir ${CURDIR} )
	$(comand_debug_compile)
	$(comand_debug_run)

release: $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
	$(info   work_dir ${CURDIR} )
	$(comand_release_compile)
	$(comand_release_run)
	
debug: $(GAME_ROOT_SOURCES) $(ENGINE_ROOT_SOURCES) $(ENGINE_CHILD_SOURCES)
	$(info   work_dir ${CURDIR} )
	$(comand_debug_compile)
	$(comand_debug_run)

################################## END RULES ################################################
