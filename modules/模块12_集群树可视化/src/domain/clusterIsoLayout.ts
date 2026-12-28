// R9 子集窄 shim（2026-10-27）：clusterIsoLayout 反拆移出 R9。
// 只保留布局入口，避免调用点退化为 any。
// 2026-12-25：按 clusterIsoGeometry + labelSolver + R5 口径补齐纯 TS 实现，
// 消除对构建产物 ../../dist/index.js 的反向依赖。
import {
  ISO_LABEL_HEIGHT,
  buildClusterIsoObstacles,
  projectClusterIso,
  type ClusterIsoBounds,
  type ClusterIsoLayout,
  type ClusterIsoPoint
} from './clusterIsoGeometry'
import { solveLabelPlacement } from './labelSolver'
import type { ClusterTreeVM } from './clusterTree'

export interface ClusterIsoLayoutOptions {
  baseL?: number
  [key: string]: unknown
}

export const layoutClusterIso = (
  vm: ClusterTreeVM,
  options: ClusterIsoLayoutOptions = {}
): ClusterIsoLayout => {
  const projection = projectClusterIso(vm, options)
  const obstacles = buildClusterIsoObstacles(projection.raw)
  const placed: ClusterIsoPoint[] = []
  const nodes: ClusterIsoPoint[] = []

  for (let index = 0; index < projection.raw.length; index += 1) {
    const raw = projection.raw[index]
    const placement = solveLabelPlacement(
      raw,
      raw.id === vm.rootId,
      obstacles,
      placed,
      obstacles[index]
    )
    const point: ClusterIsoPoint = {
      id: raw.id,
      depth: raw.depth,
      row: raw.row,
      x: raw.x,
      y: raw.y,
      worldL: raw.worldL,
      labelX: placement.labelX,
      labelY: placement.labelY,
      labelWidth: placement.labelWidth
    }
    nodes.push(point)
    if (placement.labelWidth > 0) placed.push(point)
  }

  let minX = Infinity
  let minY = Infinity
  let maxX = -Infinity
  let maxY = -Infinity
  const expand = (x: number, y: number, w: number, h: number): void => {
    minX = Math.min(minX, x)
    minY = Math.min(minY, y)
    maxX = Math.max(maxX, x + w)
    maxY = Math.max(maxY, y + h)
  }
  for (const point of nodes) {
    const half = 0.866 * point.worldL
    expand(point.x - half, point.y - 1.5 * point.worldL, half * 2, 2 * point.worldL)
    if (point.labelWidth > 0) {
      expand(point.labelX, point.labelY, point.labelWidth, ISO_LABEL_HEIGHT)
    }
  }
  if (!Number.isFinite(minX)) {
    minX = 0
    minY = 0
    maxX = 0
    maxY = 0
  }
  const bounds: ClusterIsoBounds = { minX, minY, maxX, maxY }
  const maxDepth = nodes.reduce((max, point) => Math.max(max, point.depth), 0)

  return {
    rootId: vm.rootId,
    nodes,
    maxDepth,
    width: Math.max(1, maxX - minX),
    height: Math.max(1, maxY - minY),
    bounds,
    baseL: projection.baseL,
    leafGap: projection.leafGap,
    depthGap: projection.depthGap
  }
}
