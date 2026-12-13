const { pool } = require("../../database/connection");
const crypto = require("crypto");
const { applyQueryModifiers } = require("../../utils/queryBuilder");
const { getUserBranchId, dbCache } = require("../../services/accessChecker.service");
const cacheService = require("../../services/cache.service");
const { ApiError } = require("../../utils/ApiError");
const { isValidPlatform } = require("../../utils/platformHelper");
const { broadcastEntityEvent } = require("../../services/realtime.service");

class CompaniesService {
  async getCompanies(query, user, platform = null) {
    let role = "student";
    let userBranchId = null;
    if (user) {
      role = user.role || "student";
      if (role !== "admin" && role !== "content_manager") {
        userBranchId = await getUserBranchId(user.id);
      }
    }

    const cacheKey = `companies:role:${role}:branch:${userBranchId}:platform:${platform}:query:${JSON.stringify(query)}`;
    const cached = cacheService.get(cacheKey);
    if (cached) {
      return cached;
    }

    let filterClause = "";
    if (role !== "admin" && role !== "content_manager") {
      filterClause = " WHERE (UPPER(publication_status) = 'PUBLISHED' OR publication_status IS NULL)";
    }

    const baseQuery = `
      SELECT 
        id, 
        name, 
        description, 
        logo_url AS "logoUrl",
        access_type AS "accessType",
        is_premium AS "isPremium",
        price,
        sell_type AS "sellType",
        display_order AS "displayOrder",
        created_at AS "createdAt",
        created_by AS "createdBy",
        publication_status AS "publicationStatus",
        platform,
        platform
      FROM companies
      ${filterClause}
    `;
    const { sql, values } = applyQueryModifiers(baseQuery, query, 'COALESCE(display_order, 999999) ASC, created_at ASC', userBranchId, platform, role);
    const result = await pool.query(sql, values);
    
    cacheService.set(cacheKey, result.rows, 300);
    return result.rows;
  }

  async saveCompany(body) {
    const { id, name, description, logoUrl, accessType, isPremium, price, sellType, displayOrder, createdAt, createdBy, publicationStatus, platform: rawPlatform } = body;
    const compId = id || crypto.randomUUID();
    const targetDisplayOrder = displayOrder !== undefined && displayOrder !== null ? displayOrder : Math.floor(Date.now() / 1000);
    let platform = "web";
    if (rawPlatform !== undefined && rawPlatform !== null) {
      platform = String(rawPlatform).toLowerCase();
      if (!isValidPlatform(platform)) {
        throw new ApiError(400, "Invalid platform value. Must be 'web', 'app', or 'both'.");
      }
    } else if (id) {
      const existing = await pool.query("SELECT platform FROM companies WHERE id = $1", [id]);
      if (existing.rows.length > 0 && existing.rows[0].platform) {
        platform = existing.rows[0].platform;
      }
    }

    let parsedCreatedAtMs = Date.now();
    if (createdAt !== null && createdAt !== undefined && createdAt !== "") {
      if (typeof createdAt === "number" && !isNaN(createdAt)) {
        parsedCreatedAtMs = createdAt;
      } else {
        const num = Number(createdAt);
        if (!isNaN(num) && num > 0) {
          parsedCreatedAtMs = num;
        } else {
          const parsed = Date.parse(createdAt);
          if (!isNaN(parsed)) {
            parsedCreatedAtMs = parsed;
          }
        }
      }
    }

    let isCompaniesCreatedAtBigint = false;
    try {
      const colCheck = await pool.query(
        "SELECT data_type FROM information_schema.columns WHERE table_name = 'companies' AND column_name = 'created_at'"
      );
      if (colCheck.rows.length > 0 && colCheck.rows[0].data_type === "bigint") {
        isCompaniesCreatedAtBigint = true;
      }
    } catch (_) {}

    const finalCreatedAt = isCompaniesCreatedAtBigint
      ? parsedCreatedAtMs
      : new Date(parsedCreatedAtMs);

    await pool.query(
      `INSERT INTO companies (
        id, name, description, logo_url, access_type, is_premium, price, sell_type, display_order, created_at, created_by, publication_status, platform
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
       ON CONFLICT (id) DO UPDATE
       SET name = EXCLUDED.name, 
           description = EXCLUDED.description, 
           logo_url = EXCLUDED.logo_url,
           access_type = EXCLUDED.access_type,
           is_premium = EXCLUDED.is_premium,
           price = EXCLUDED.price,
           sell_type = EXCLUDED.sell_type,
           display_order = EXCLUDED.display_order,
           created_at = EXCLUDED.created_at,
           created_by = COALESCE(companies.created_by, EXCLUDED.created_by),
           publication_status = EXCLUDED.publication_status,
           platform = EXCLUDED.platform`,
      [
        compId, 
        name, 
        description || null, 
        logoUrl || null,
        accessType || 'free',
        isPremium !== undefined ? isPremium : false,
        price || 0,
        sellType || 'pack',
        targetDisplayOrder,
        finalCreatedAt,
        createdBy || null,
        publicationStatus || 'PUBLISHED',
        platform
      ]
    );
    dbCache.clear();
    cacheService.invalidatePattern("companies");
    broadcastEntityEvent({
      entity: "company",
      action: id ? "updated" : "created",
      id: compId,
      platform,
      data: { id: compId, name, platform, publicationStatus: publicationStatus || "PUBLISHED" }
    });
    return { success: true };
  }

  async deleteCompany(id) {
    await pool.query("DELETE FROM companies WHERE id = $1", [id]);
    dbCache.clear();
    cacheService.invalidatePattern("companies");
    broadcastEntityEvent({
      entity: "company",
      action: "deleted",
      id,
      platform: "both",
      data: { id }
    });
    return { success: true };
  }

  async getExams(user, platform = null) {
    let role = "student";
    if (user) {
      role = user.role || "student";
    }

    let result;
    if (role === "admin" || role === "content_manager") {
      result = await pool.query("SELECT *, publication_status AS \"publicationStatus\", platform FROM exams ORDER BY created_at DESC");
    } else {
      const p = platform ? platform.toLowerCase() : "app";
      result = await pool.query(
        "SELECT *, publication_status AS \"publicationStatus\", platform FROM exams WHERE (UPPER(publication_status) = 'PUBLISHED' OR publication_status IS NULL) AND (platform = 'both' OR platform = $1) ORDER BY created_at DESC",
        [p]
      );
    }
    return result.rows;
  }

  async saveExam(body) {
    const { id, title, description, publicationStatus, platform: rawPlatform } = body;
    const examId = id || crypto.randomUUID();
    const platform = rawPlatform !== undefined && rawPlatform !== null ? String(rawPlatform).toLowerCase() : "both";
    if (!isValidPlatform(platform)) {
      throw new ApiError(400, "Invalid platform value. Must be 'web', 'app', or 'both'.");
    }
    await pool.query(
      `INSERT INTO exams (id, title, description, publication_status, platform)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (id) DO UPDATE
       SET title = EXCLUDED.title, 
           description = EXCLUDED.description,
           publication_status = EXCLUDED.publication_status,
           platform = EXCLUDED.platform`,
      [examId, title, description || null, publicationStatus || 'PUBLISHED', platform]
    );
    broadcastEntityEvent({
      entity: "exam",
      action: id ? "updated" : "created",
      id: examId,
      platform,
      data: { id: examId, title, platform, publicationStatus: publicationStatus || "PUBLISHED" }
    });
    return { success: true };
  }

  async deleteExam(id) {
    await pool.query("DELETE FROM exams WHERE id = $1", [id]);
    broadcastEntityEvent({
      entity: "exam",
      action: "deleted",
      id,
      platform: "both",
      data: { id }
    });
    return { success: true };
  }

  async getHierarchyNodes(query, user, platform = null) {
    let role = "student";
    let userBranchId = null;
    if (user) {
      role = user.role || "student";
      if (role !== "admin" && role !== "content_manager") {
        userBranchId = await getUserBranchId(user.id);
      }
    }

    const cacheKey = `hierarchy_nodes:role:${role}:branch:${userBranchId}:platform:${platform}:query:${JSON.stringify(query)}`;
    const cached = cacheService.get(cacheKey);
    if (cached) {
      return cached;
    }

    let filterClause = "";
    if (role !== "admin" && role !== "content_manager") {
      filterClause = " WHERE (UPPER(publication_status) = 'PUBLISHED' OR publication_status IS NULL)";
    }

    const baseQuery = `
      SELECT 
        id, 
        name, 
        type, 
        parent_id AS "parentId",
        description,
        access_type AS "accessType",
        is_premium AS "isPremium",
        sell_type AS "sellType",
        display_order AS "displayOrder",
        created_at AS "createdAt",
        created_by AS "createdBy",
        publication_status AS "publicationStatus",
        platform
      FROM hierarchy_nodes
      ${filterClause}
    `;
    const { sql, values } = applyQueryModifiers(baseQuery, query, 'COALESCE(display_order, 999999) ASC, created_at ASC', userBranchId, platform, role);
    const result = await pool.query(sql, values);
    
    cacheService.set(cacheKey, result.rows, 300);
    return result.rows;
  }

  async saveHierarchyNode(body) {
    const { id, name, type, parentId, description, accessType, isPremium, sellType, displayOrder, createdAt, createdBy, publicationStatus, platform: rawPlatform } = body;
    const nodeId = id || crypto.randomUUID();
    const targetDisplayOrder = displayOrder !== undefined && displayOrder !== null ? displayOrder : Math.floor(Date.now() / 1000);
    let platform = "web";
    if (rawPlatform !== undefined && rawPlatform !== null) {
      platform = String(rawPlatform).toLowerCase();
      if (!isValidPlatform(platform)) {
        throw new ApiError(400, "Invalid platform value. Must be 'web', 'app', or 'both'.");
      }
    } else if (id) {
      const existing = await pool.query("SELECT platform FROM hierarchy_nodes WHERE id = $1", [id]);
      if (existing.rows.length > 0 && existing.rows[0].platform) {
        platform = existing.rows[0].platform;
      }
    }

    let parsedCreatedAt = Date.now();
    if (createdAt !== null && createdAt !== undefined && createdAt !== "") {
      if (typeof createdAt === "number" && !isNaN(createdAt)) {
        parsedCreatedAt = createdAt;
      } else {
        const num = Number(createdAt);
        if (!isNaN(num) && num > 0) {
          parsedCreatedAt = num;
        } else {
          const parsed = Date.parse(createdAt);
          if (!isNaN(parsed)) {
            parsedCreatedAt = parsed;
          }
        }
      }
    }

    await pool.query(
      `INSERT INTO hierarchy_nodes (
        id, name, type, parent_id, description, access_type, is_premium, sell_type, display_order, created_at, created_by, publication_status, platform
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
       ON CONFLICT (id) DO UPDATE
       SET name = EXCLUDED.name, 
           type = EXCLUDED.type, 
           parent_id = EXCLUDED.parent_id,
           description = EXCLUDED.description,
           access_type = EXCLUDED.access_type,
           is_premium = EXCLUDED.is_premium,
           sell_type = EXCLUDED.sell_type,
           display_order = EXCLUDED.display_order,
           created_at = EXCLUDED.created_at,
           created_by = COALESCE(hierarchy_nodes.created_by, EXCLUDED.created_by),
           publication_status = EXCLUDED.publication_status,
           platform = EXCLUDED.platform`,
      [
        nodeId, 
        name, 
        type, 
        parentId || null, 
        description || null, 
        accessType || 'free', 
        isPremium !== undefined ? isPremium : false, 
        sellType || 'pack', 
        targetDisplayOrder,
        parsedCreatedAt,
        createdBy || null,
        publicationStatus || 'PUBLISHED',
        platform
      ]
    );
    cacheService.invalidatePattern("hierarchy_nodes");
    broadcastEntityEvent({
      entity: "hierarchy",
      action: id ? "updated" : "created",
      id: nodeId,
      platform,
      data: { id: nodeId, name, type, parentId: parentId || null, platform }
    });
    return { success: true };
  }

  async deleteHierarchyNode(id) {
    await pool.query("DELETE FROM hierarchy_nodes WHERE id = $1", [id]);
    cacheService.invalidatePattern("hierarchy_nodes");
    broadcastEntityEvent({
      entity: "hierarchy",
      action: "deleted",
      id,
      platform: "both",
      data: { id }
    });
    return { success: true };
  }
}

module.exports = new CompaniesService();
