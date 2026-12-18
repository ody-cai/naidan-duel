#!/usr/bin/env node
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

const input = process.argv[2] ?? 'asset-provenance.json'
const file = resolve(process.cwd(), input)
const errors = []
const decisions = new Set([
  'existing',
  'catalog_direct',
  'catalog_adapted',
  'intentional_procedural',
  'procedural_gap',
  'unresolved',
])
const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value)
const addError = (path, message) => errors.push(`${path}: ${message}`)

let manifest
try {
  manifest = JSON.parse(readFileSync(file, 'utf8'))
} catch (error) {
  console.error(`Invalid asset provenance JSON at ${file}: ${error.message}`)
  process.exit(1)
}

if (!isRecord(manifest)) {
  addError('$', 'expected a JSON object')
} else {
  if (manifest.version !== 1) addError('version', 'expected version 1')
  if (!isRecord(manifest.assets)) {
    addError('assets', 'expected an object keyed by project-relative asset paths')
  } else {
    for (const [assetPath, asset] of Object.entries(manifest.assets)) {
      const at = `assets[${JSON.stringify(assetPath)}]`
      if (!assetPath || assetPath.startsWith('/') || assetPath.split('/').includes('..')) {
        addError(at, 'asset key must be a project-relative path')
      }
      if (!isRecord(asset)) {
        addError(at, 'expected an asset record object')
        continue
      }
      if (typeof asset.sha256 !== 'string' || !/^(?:sha256:)?[a-f0-9]{64}$/i.test(asset.sha256)) {
        addError(`${at}.sha256`, 'expected a 64-character SHA-256 value, optionally prefixed with sha256:')
      }
      if (!Number.isSafeInteger(asset.size) || asset.size < 0) {
        addError(`${at}.size`, 'expected a non-negative integer byte size')
      }
      if (asset.transformations !== undefined && !Array.isArray(asset.transformations)) {
        addError(`${at}.transformations`, 'expected an array')
        continue
      }
      for (const [index, transformation] of (asset.transformations ?? []).entries()) {
        const path = `${at}.transformations[${index}]`
        if (typeof transformation === 'string') {
          addError(path, 'legacy string format is not supported; use an object with a non-empty "operation" field')
        } else if (!isRecord(transformation)) {
          addError(path, 'expected an object with a non-empty "operation" field')
        } else if (typeof transformation.operation !== 'string' || !transformation.operation.trim()) {
          addError(`${path}.operation`, 'required; expected a non-empty string')
        }
      }
    }
  }

  if (manifest.visualCoverage !== undefined) {
    const coverage = manifest.visualCoverage
    if (!isRecord(coverage)) {
      addError('visualCoverage', 'expected an object')
    } else {
      if (coverage.version !== 1) addError('visualCoverage.version', 'expected version 1')
      if (coverage.resolutions !== undefined && !isRecord(coverage.resolutions)) {
        addError('visualCoverage.resolutions', 'expected an object keyed by visual role IDs')
      } else {
        for (const [roleId, resolution] of Object.entries(coverage.resolutions ?? {})) {
          const at = `visualCoverage.resolutions[${JSON.stringify(roleId)}]`
          if (!/^[a-z0-9][a-z0-9_-]{0,63}$/.test(roleId)) {
            addError(at, 'invalid visual role ID')
          }
          if (!isRecord(resolution)) {
            addError(at, 'legacy string resolutions are not supported; use an object with a valid "decision"')
            continue
          }
          if (!decisions.has(resolution.decision)) {
            addError(`${at}.decision`, `required; expected one of: ${[...decisions].join(', ')}`)
          }
          for (const field of ['assetIds', 'procedureIds', 'attemptIds']) {
            if (resolution[field] !== undefined && (!Array.isArray(resolution[field]) || resolution[field].some(item => typeof item !== 'string' || !item.trim()))) {
              addError(`${at}.${field}`, 'expected an array of non-empty strings')
            }
          }
          if (resolution.residualGap !== undefined && (typeof resolution.residualGap !== 'string' || !resolution.residualGap.trim())) {
            addError(`${at}.residualGap`, 'expected a non-empty string when provided')
          }
        }
      }
    }
  }
}

if (errors.length) {
  console.error(`Asset provenance validation failed (${errors.length} issue${errors.length === 1 ? '' : 's'}):`)
  for (const error of errors) console.error(`- ${error}`)
  process.exit(1)
}

const assetCount = Object.keys(manifest.assets).length
const transformationCount = Object.values(manifest.assets)
  .reduce((total, asset) => total + (asset.transformations?.length ?? 0), 0)
const resolutionCount = Object.keys(manifest.visualCoverage?.resolutions ?? {}).length
console.log(`Asset provenance OK: ${assetCount} assets, ${transformationCount} transformations, ${resolutionCount} visual coverage resolutions.`)
