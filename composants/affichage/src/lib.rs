//! Affichage HALK sans carte graphique pour Android 12L.
//! Un seul code source, deux bibliotheques : hwcomposer.halk.so (fonction `hwc`)
//! et gralloc.halk.so (fonction `gralloc`). Interfaces C de libhardware.
#![allow(clippy::missing_safety_doc)]
pub mod abi;
pub mod gralloc;
pub mod hwc;
pub mod kms;
pub mod pixels;
pub mod scene;
