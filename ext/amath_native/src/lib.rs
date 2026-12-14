//! Amath Native Extension
//!
//! The MRI tier of amath: it compiles the engine's amath-rs crate
//! with its magnus bindings enabled.

use magnus::{Error, Ruby};

/// Initialize the Amath native extension
///
/// This sets up Amath::Native with the transport queries and the two
/// parse requests from amath-rs.
#[magnus::init]
fn init(ruby: &Ruby) -> Result<(), Error> {
    // The native surface is Ractor-callable: a parse is strings in, JSON
    // out, through the engine's own immutable artifact tables. No Ruby
    // object is retained across a call.
    unsafe { rb_sys::rb_ext_ractor_safe(true) };

    amath::ruby::init(ruby)
}
