cmake_minimum_required(VERSION 3.27)

project(facet-csd
    DESCRIPTION "Move and resize windows from client-side title bars in Hyprland"
    VERSION 1.0
)

set(CMAKE_CXX_STANDARD 23)

add_library(facet-csd SHARED main.cpp)

find_package(PkgConfig REQUIRED)
pkg_check_modules(deps REQUIRED IMPORTED_TARGET
    hyprland
    libdrm
    libinput
    libudev
    pixman-1
    wayland-server
    xkbcommon
)
target_link_libraries(facet-csd PRIVATE rt PkgConfig::deps)

install(TARGETS facet-csd)
