//! Native bindings of the Factorized Gradient Noise (FGN) Rust core for R.
//!
//! This crate contains no numerical algorithms: every value, gradient and cache update is computed by the
//! released `factorized-noise` crate (pinned to an exact version). The code here converts R objects, validates
//! them with R-friendly (one-based) messages, evaluates matrices in bounded-memory chunks and owns the
//! incremental caches behind external pointers.

use extendr_api::prelude::*;
use factorized_noise as fgn;

/// Largest dimension and rank accepted by the core.
const MAX_DIM: usize = fgn::MAX_DIMENSION;
/// Coordinates must satisfy |x| <= 2^40.
const LIMIT: f64 = fgn::COORDINATE_LIMIT;
/// Doubles are exact integers up to 2^53; larger seeds must be given as strings.
const MAX_EXACT_DOUBLE_SEED: f64 = 9_007_199_254_740_992.0;
/// Target size of the row-major coordinate buffer used per chunk.
const CHUNK_BYTES: usize = 8 * 1024 * 1024;

type Res<T> = extendr_api::Result<T>;

fn fail<T>(message: impl Into<String>) -> Res<T> {
    Err(Error::Other(message.into()))
}

fn core(error: fgn::Error) -> Error {
    Error::Other(error.to_string())
}

// ------------------------------------------------------------------ seeds ---

/// Parses a seed: a decimal or `0x` hexadecimal string, a non-negative whole double below 2^53, or an integer.
fn parse_seed(seed: &Robj) -> Res<u64> {
    if let Some(strings) = seed.as_str_vector() {
        if strings.len() != 1 {
            return fail("`seed` must be a single value");
        }
        let text = strings[0];
        let parsed = if let Some(hex) = text.strip_prefix("0x").or_else(|| text.strip_prefix("0X"))
        {
            if hex.is_empty() || !hex.bytes().all(|b| b.is_ascii_hexdigit()) {
                None
            } else {
                Some(u64::from_str_radix(hex, 16).map_err(|_| ()))
            }
        } else if !text.is_empty() && text.bytes().all(|b| b.is_ascii_digit()) {
            Some(text.parse::<u64>().map_err(|_| ()))
        } else {
            None
        };
        return match parsed {
            None => fail("a character `seed` must be a decimal number or a 0x hexadecimal number"),
            Some(Err(())) => {
                fail("`seed` exceeds the largest 64-bit unsigned integer, 18446744073709551615")
            }
            Some(Ok(value)) => Ok(value),
        };
    }
    if let Some(integers) = seed.as_integer_slice() {
        if integers.len() != 1 {
            return fail("`seed` must be a single value");
        }
        let value = integers[0];
        if value < 0 || value == i32::MIN {
            return fail("`seed` must be a non-negative integer and not NA");
        }
        return Ok(value as u64);
    }
    if let Some(doubles) = seed.as_real_slice() {
        if doubles.len() != 1 {
            return fail("`seed` must be a single value");
        }
        let value = doubles[0];
        if !value.is_finite() || value < 0.0 || value.fract() != 0.0 {
            return fail("a numeric `seed` must be a non-negative whole number");
        }
        if value >= MAX_EXACT_DOUBLE_SEED {
            return fail(
                "a numeric `seed` must be below 2^53 to be exact; pass larger seeds as a character string, e.g. \"18446744073709551615\"",
            );
        }
        return Ok(value as u64);
    }
    fail("`seed` must be a whole number or a character string")
}

fn parse_rank(rank: &Robj) -> Res<usize> {
    let value = if let Some(integers) = rank.as_integer_slice() {
        if integers.len() != 1 || integers[0] == i32::MIN {
            return fail("`rank` must be a single non-missing whole number");
        }
        integers[0] as f64
    } else if let Some(doubles) = rank.as_real_slice() {
        if doubles.len() != 1 || !doubles[0].is_finite() || doubles[0].fract() != 0.0 {
            return fail("`rank` must be a single whole number");
        }
        doubles[0]
    } else {
        return fail("`rank` must be a single whole number");
    };
    if value < 1.0 || value > MAX_DIM as f64 {
        return fail(format!("`rank` must be between 1 and {MAX_DIM}"));
    }
    Ok(value as usize)
}

// ------------------------------------------------------------------ models ---

#[derive(Clone, Copy)]
enum Model {
    Scalar(fgn::ScalarNoise),
    Quaternion(fgn::QuaternionNoise),
    Octonion(fgn::OctonionNoise),
}

macro_rules! each {
    ($model:expr, $m:ident => $body:expr) => {
        match $model {
            Model::Scalar($m) => $body,
            Model::Quaternion($m) => $body,
            Model::Octonion($m) => $body,
        }
    };
}

fn build_model(kind: &str, seed: u64, rank: usize) -> Res<Model> {
    match kind {
        "scalar" => Ok(Model::Scalar(
            fgn::ScalarNoise::new(seed, rank).map_err(core)?,
        )),
        "quaternion" => Ok(Model::Quaternion(
            fgn::QuaternionNoise::new(seed, rank).map_err(core)?,
        )),
        "octonion" => Ok(Model::Octonion(fgn::OctonionNoise::new(seed))),
        _ => fail("unknown FGN model"),
    }
}

/// Model from the (already validated) fields of an R noise object.
fn model_from(kind: &str, seed: &str, rank: i32) -> Res<Model> {
    let seed: u64 = seed
        .parse()
        .map_err(|_| Error::Other("invalid seed in noise object".into()))?;
    build_model(kind, seed, rank.max(1) as usize)
}

/// Validates and canonicalizes the arguments of a noise constructor.
/// @return list(seed = canonical decimal string, rank = integer)
/// @noRd
#[extendr]
fn native_noise(kind: &str, seed: Robj, rank: Robj) -> Res<List> {
    let seed = parse_seed(&seed)?;
    let rank = if kind == "octonion" {
        1
    } else {
        parse_rank(&rank)?
    };
    build_model(kind, seed, rank)?;
    Ok(list!(seed = seed.to_string(), rank = rank as i32))
}

/// Derives the noise of another seed (same model and rank).
/// @noRd
#[extendr]
fn native_with_seed(kind: &str, seed: Robj, rank: i32) -> Res<String> {
    let seed = parse_seed(&seed)?;
    build_model(kind, seed, rank.max(1) as usize)?;
    Ok(seed.to_string())
}

/// Octave seed `(base + step * octave) mod 2^64`, computed exactly in 64-bit arithmetic.
/// @noRd
#[extendr]
fn native_octave_seed(seed: &str, octave: i32) -> Res<String> {
    const STEP: u64 = 0x9E37_79B9_7F4A_7C15;
    let base: u64 = seed
        .parse()
        .map_err(|_| Error::Other("invalid seed".into()))?;
    if octave < 0 {
        return fail("`octave` must be non-negative");
    }
    Ok(base
        .wrapping_add(STEP.wrapping_mul(octave as u64))
        .to_string())
}

// ------------------------------------------------------------- validation ---

/// Checks one point and reports a one-based coordinate index.
fn check_point(point: &[f64]) -> Res<()> {
    if point.is_empty() {
        return fail("`point` must have at least one coordinate");
    }
    if point.len() > MAX_DIM {
        return fail(format!(
            "dimension {} exceeds the maximum of {MAX_DIM}",
            point.len()
        ));
    }
    for (index, &value) in point.iter().enumerate() {
        check_coordinate(index + 1, value)?;
    }
    Ok(())
}

fn check_coordinate(position: usize, value: f64) -> Res<()> {
    if !value.is_finite() {
        return fail(format!("coordinate {position} is missing or not finite"));
    }
    if value.abs() > LIMIT {
        return fail(format!(
            "coordinate {position} = {value} is outside [-2^40, 2^40]"
        ));
    }
    Ok(())
}

/// A column-major `rows x cols` matrix view, validated.
fn matrix_view(points: &Robj) -> Res<(&[f64], usize, usize)> {
    let dim_attr = points
        .get_attrib("dim")
        .ok_or_else(|| Error::Other("`points` must be a numeric matrix".into()))?;
    let dim = dim_attr
        .as_integer_slice()
        .ok_or_else(|| Error::Other("`points` must be a numeric matrix".into()))?
        .iter()
        .map(|&x| x as usize)
        .collect::<Vec<_>>();
    if dim.len() != 2 {
        return fail("`points` must be a numeric matrix");
    }
    let data = points
        .as_real_slice()
        .ok_or_else(|| Error::Other("`points` must be a double matrix".into()))?;
    Ok((data, dim[0], dim[1]))
}

/// Finds the first invalid entry in row order and reports it with one-based indices.
fn check_matrix(data: &[f64], rows: usize, cols: usize) -> Res<()> {
    if cols == 0 {
        return fail("`points` must have at least one column (dimension)");
    }
    if cols > MAX_DIM {
        return fail(format!("dimension {cols} exceeds the maximum of {MAX_DIM}"));
    }
    let mut worst: Option<(usize, usize, f64)> = None;
    for col in 0..cols {
        let column = &data[col * rows..(col + 1) * rows];
        let first = column
            .iter()
            .position(|v| !v.is_finite() || v.abs() > LIMIT);
        if let Some(row) = first {
            let better = match worst {
                None => true,
                Some((r, _, _)) => row < r,
            };
            if better {
                worst = Some((row, col, column[row]));
            }
        }
    }
    if let Some((row, col, value)) = worst {
        let reason = if value.is_finite() {
            "is outside [-2^40, 2^40]"
        } else {
            "is missing or not finite"
        };
        return fail(format!(
            "row {}, column {}: coordinate {reason}",
            row + 1,
            col + 1
        ));
    }
    Ok(())
}

// ------------------------------------------------------- single evaluation ---

/// @noRd
#[extendr]
fn native_sample(kind: &str, seed: &str, rank: i32, point: &[f64]) -> Res<f64> {
    check_point(point)?;
    let model = model_from(kind, seed, rank)?;
    each!(&model, m => m.sample(point).map_err(core))
}

/// @return list(value, gradient)
/// @noRd
#[extendr]
fn native_value_gradient(kind: &str, seed: &str, rank: i32, point: &[f64]) -> Res<List> {
    check_point(point)?;
    let model = model_from(kind, seed, rank)?;
    let mut gradient = vec![0.0; point.len()];
    let value = each!(&model, m => m.value_gradient_into(point, &mut gradient).map_err(core))?;
    Ok(list!(value = value, gradient = gradient))
}

// ------------------------------------------------------- batch evaluation ---

/// Evaluates a column-major matrix of points in bounded-memory chunks with the core's batch kernels.
/// `mode`: 0 values, 1 gradients, 2 both.
/// @noRd
#[extendr]
fn native_batch(kind: &str, seed: &str, rank: i32, points: Robj, mode: i32) -> Res<Robj> {
    let model = model_from(kind, seed, rank)?;
    let (data, rows, cols) = matrix_view(&points)?;
    check_matrix(data, rows, cols)?;
    let want_values = mode != 1;
    let want_gradients = mode != 0;
    let mut values = vec![0.0; if want_values { rows } else { 0 }];
    let total = rows
        .checked_mul(cols)
        .ok_or_else(|| Error::Other("matrix is too large".into()))?;
    let mut gradients = vec![0.0; if want_gradients { total } else { 0 }];

    let chunk = (CHUNK_BYTES / (8 * cols)).clamp(1, 1 << 16);
    let mut buffer = vec![0.0; chunk.min(rows.max(1)) * cols];
    let mut chunk_values = vec![0.0; chunk.min(rows.max(1))];
    let mut chunk_gradients = vec![0.0; if want_gradients { buffer.len() } else { 0 }];
    let mut start = 0;
    while start < rows {
        let count = chunk.min(rows - start);
        let block = &mut buffer[..count * cols];
        // column-major R matrix -> row-major block (the core's batch layout)
        for col in 0..cols {
            let column = &data[col * rows + start..col * rows + start + count];
            for (i, &x) in column.iter().enumerate() {
                block[i * cols + col] = x;
            }
        }
        if want_gradients {
            each!(&model, m => m.value_gradient_batch_into(block, cols, &mut chunk_values[..count], &mut chunk_gradients[..count * cols]).map_err(core))?;
            for col in 0..cols {
                let out = &mut gradients[col * rows + start..col * rows + start + count];
                for (i, slot) in out.iter_mut().enumerate() {
                    *slot = chunk_gradients[i * cols + col];
                }
            }
        } else {
            each!(&model, m => m.sample_batch_into(block, cols, &mut chunk_values[..count]).map_err(core))?;
        }
        if want_values {
            values[start..start + count].copy_from_slice(&chunk_values[..count]);
        }
        start += count;
    }

    let mut gradient_matrix: Robj = r!(gradients);
    if want_gradients {
        gradient_matrix.set_attrib("dim", [rows as i32, cols as i32])?;
    }
    Ok(match mode {
        0 => r!(values),
        1 => gradient_matrix,
        _ => list!(value = values, gradient = gradient_matrix).into(),
    })
}

// ------------------------------------------------------------------ caches ---

enum CacheKind {
    Scalar(fgn::ScalarCache),
    Quaternion(fgn::QuaternionCache),
    Octonion(fgn::OctonionCache),
}

struct CacheBox {
    kind: &'static str,
    inner: CacheKind,
}

macro_rules! cache_each {
    ($cache:expr, $c:ident => $body:expr) => {
        match &$cache.inner {
            CacheKind::Scalar($c) => $body,
            CacheKind::Quaternion($c) => $body,
            CacheKind::Octonion($c) => $body,
        }
    };
}

macro_rules! cache_each_mut {
    ($cache:expr, $c:ident => $body:expr) => {
        match &mut $cache.inner {
            CacheKind::Scalar($c) => $body,
            CacheKind::Quaternion($c) => $body,
            CacheKind::Octonion($c) => $body,
        }
    };
}

fn cache_ref(robj: &Robj) -> Res<&ExternalPtr<CacheBox>> {
    <&ExternalPtr<CacheBox>>::try_from(robj)
        .map_err(|_| Error::Other("invalid FGN cache: the external pointer is missing, was restored from a saved session, or has the wrong type".into()))
}

fn cache_mut(robj: &mut Robj) -> Res<&mut ExternalPtr<CacheBox>> {
    <&mut ExternalPtr<CacheBox>>::try_from(robj)
        .map_err(|_| Error::Other("invalid FGN cache: the external pointer is missing, was restored from a saved session, or has the wrong type".into()))
}

fn static_kind(kind: &str) -> Res<&'static str> {
    match kind {
        "scalar" => Ok("scalar"),
        "quaternion" => Ok("quaternion"),
        "octonion" => Ok("octonion"),
        _ => fail("unknown FGN model"),
    }
}

/// @noRd
#[extendr]
fn native_cache_new(
    kind: &str,
    seed: &str,
    rank: i32,
    point: &[f64],
) -> Res<ExternalPtr<CacheBox>> {
    check_point(point)?;
    let model = model_from(kind, seed, rank)?;
    let inner = match &model {
        Model::Scalar(m) => CacheKind::Scalar(m.create_cache(point).map_err(core)?),
        Model::Quaternion(m) => CacheKind::Quaternion(m.create_cache(point).map_err(core)?),
        Model::Octonion(m) => CacheKind::Octonion(m.create_cache(point).map_err(core)?),
    };
    Ok(ExternalPtr::new(CacheBox {
        kind: static_kind(kind)?,
        inner,
    }))
}

fn axis_index(axis: i32, dimension: usize) -> Res<usize> {
    if axis == i32::MIN {
        return fail("`axis` must not be NA");
    }
    if axis < 1 || axis as usize > dimension {
        return fail(format!(
            "axis {axis} is out of bounds for dimension {dimension} (axes are numbered from 1)"
        ));
    }
    Ok(axis as usize - 1)
}

/// @noRd
#[extendr]
fn native_cache_update(mut cache: Robj, axis: i32, value: f64) -> Res<()> {
    let handle = cache_mut(&mut cache)?;
    let dimension = cache_each!(handle, c => c.dimension());
    let index = axis_index(axis, dimension)?;
    check_coordinate(axis as usize, value)?;
    cache_each_mut!(handle, c => c.update(index, value).map_err(core))
}

/// @noRd
#[extendr]
fn native_cache_update_many(mut cache: Robj, axes: &[i32], values: &[f64]) -> Res<()> {
    if axes.len() != values.len() {
        return fail("`axes` and `values` must have the same length");
    }
    let handle = cache_mut(&mut cache)?;
    let dimension = cache_each!(handle, c => c.dimension());
    let mut updates = Vec::with_capacity(axes.len());
    for (&axis, &value) in axes.iter().zip(values) {
        let index = axis_index(axis, dimension)?;
        check_coordinate(axis as usize, value)?;
        updates.push((index, value));
    }
    // the core validates the whole batch again and applies it atomically, in input order
    cache_each_mut!(handle, c => c.update_many(&updates).map_err(core))
}

/// @noRd
#[extendr]
fn native_cache_value(cache: Robj) -> Res<f64> {
    let handle = cache_ref(&cache)?;
    Ok(cache_each!(handle, c => c.value()))
}

/// @noRd
#[extendr]
fn native_cache_point(cache: Robj) -> Res<Vec<f64>> {
    let handle = cache_ref(&cache)?;
    Ok(cache_each!(handle, c => c.point().to_vec()))
}

/// @noRd
#[extendr]
fn native_cache_rebuild(mut cache: Robj) -> Res<()> {
    let handle = cache_mut(&mut cache)?;
    cache_each_mut!(handle, c => c.rebuild());
    Ok(())
}

/// @noRd
#[extendr]
fn native_cache_clone(cache: Robj) -> Res<ExternalPtr<CacheBox>> {
    let handle = cache_ref(&cache)?;
    let inner = match &handle.inner {
        CacheKind::Scalar(c) => CacheKind::Scalar(c.clone()),
        CacheKind::Quaternion(c) => CacheKind::Quaternion(c.clone()),
        CacheKind::Octonion(c) => CacheKind::Octonion(c.clone()),
    };
    Ok(ExternalPtr::new(CacheBox {
        kind: handle.kind,
        inner,
    }))
}

/// @return list(model, seed, rank, dimension, value, bytes)
/// @noRd
#[extendr]
fn native_cache_info(cache: Robj) -> Res<List> {
    let handle = cache_ref(&cache)?;
    let (seed, rank, dimension, bytes) = cache_each!(
        handle,
        c => (c.noise().seed().to_string(), c.noise().rank(), c.dimension(), c.retained_bytes())
    );
    Ok(list!(
        model = handle.kind,
        seed = seed,
        rank = rank as i32,
        dimension = dimension as i32,
        bytes = bytes as f64
    ))
}

/// Constants of the numerical contract.
/// @noRd
#[extendr]
fn native_limits() -> List {
    list!(
        coordinate_limit = LIMIT,
        max_dimension = MAX_DIM as i32,
        max_rank = MAX_DIM as i32
    )
}

extendr_module! {
    mod factorizednoise;
    fn native_noise;
    fn native_with_seed;
    fn native_octave_seed;
    fn native_sample;
    fn native_value_gradient;
    fn native_batch;
    fn native_cache_new;
    fn native_cache_update;
    fn native_cache_update_many;
    fn native_cache_value;
    fn native_cache_point;
    fn native_cache_rebuild;
    fn native_cache_clone;
    fn native_cache_info;
    fn native_limits;
}
