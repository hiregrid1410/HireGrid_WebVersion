const { pool } = require("../../database/connection");
const crypto = require("crypto");
const { ApiError } = require("../../utils/ApiError");
const { broadcastEntityEvent } = require("../../services/realtime.service");

class NewsService {
  async getAllNewsAdmin(query) {
    const { status } = query || {};
    let sql = "SELECT * FROM news_posts";
    const values = [];

    if (status) {
      sql += " WHERE status = $1";
      values.push(status);
    }

    sql += " ORDER BY created_at DESC";
    const result = await pool.query(sql, values);
    return result.rows.map(this._mapRow);
  }

  async getPublishedNews(req) {
    const platform = (req.platform || req.headers["x-platform"] || "").toLowerCase();
    // Strict platform constraint: only return for app, never web
    if (platform === "web") {
      return [];
    }

    const limit = Math.max(1, Math.min(50, parseInt(req.query?.limit, 10) || 10));
    const offset = Math.max(0, parseInt(req.query?.offset, 10) || 0);

    const result = await pool.query(
      `SELECT * FROM news_posts 
       WHERE status = 'published' AND platform = 'app'
       ORDER BY COALESCE(published_at, created_at) DESC
       LIMIT $1 OFFSET $2`,
      [limit, offset]
    );

    return result.rows.map(this._mapRow);
  }

  async getNewsById(id) {
    const result = await pool.query("SELECT * FROM news_posts WHERE id = $1", [id]);
    if (result.rows.length === 0) {
      throw new ApiError(404, "News post not found");
    }
    return this._mapRow(result.rows[0]);
  }

  async createNews(body, user) {
    const { title, body: textBody, information, imageUrl, status } = body;
    const resolvedTitle = (title && title.trim()) ? title.trim() : "Announcement";
    const combinedBody = [textBody, information].filter(v => v && String(v).trim()).join("\n\n").trim();

    const id = body.id || crypto.randomUUID();
    const resolvedStatus = status === "published" ? "published" : "draft";
    const publishedAt = resolvedStatus === "published" ? new Date() : null;
    const userId = user ? (user.id || user.uid) : "admin";

    await pool.query(
      `INSERT INTO news_posts (
        id, title, body, image_url, status, platform, created_by, created_at, updated_at, published_at
      ) VALUES ($1, $2, $3, $4, $5, 'app', $6, NOW(), NOW(), $7)`,
      [id, resolvedTitle, combinedBody, imageUrl || null, resolvedStatus, userId, publishedAt]
    );

    if (resolvedStatus === "published") {
      await this._notifyStudents(resolvedTitle, combinedBody || "New update available in the app.");
      broadcastEntityEvent({
        entity: "news",
        action: "created",
        id,
        platform: "app",
        data: { id, title: resolvedTitle, status: resolvedStatus }
      });
    }

    return { success: true, id };
  }

  async updateNews(id, body, user) {
    const existing = await pool.query("SELECT * FROM news_posts WHERE id = $1", [id]);
    if (existing.rows.length === 0) {
      throw new ApiError(404, "News post not found");
    }
    const current = existing.rows[0];

    const title = body.title !== undefined ? body.title.trim() : current.title;
    const textBody = body.body !== undefined ? body.body.trim() : current.body;
    const imageUrl = body.imageUrl !== undefined ? body.imageUrl : current.image_url;
    let status = body.status !== undefined ? body.status : current.status;
    if (status !== "draft" && status !== "published") {
      status = current.status;
    }

    let publishedAt = current.published_at;
    if (status === "published" && !current.published_at) {
      publishedAt = new Date();
    } else if (status === "draft") {
      publishedAt = null;
    }

    await pool.query(
      `UPDATE news_posts
       SET title = $1, body = $2, image_url = $3, status = $4, platform = 'app', updated_at = NOW(), published_at = $5
       WHERE id = $6`,
      [title, textBody, imageUrl || null, status, publishedAt, id]
    );

    broadcastEntityEvent({
      entity: "news",
      action: status === "published" ? "updated" : "unpublished",
      id,
      platform: "app",
      data: { id, title, status }
    });

    return { success: true, id };
  }

  async deleteNews(id) {
    const existing = await pool.query("SELECT * FROM news_posts WHERE id = $1", [id]);
    if (existing.rows.length === 0) {
      throw new ApiError(404, "News post not found");
    }

    await pool.query("DELETE FROM news_posts WHERE id = $1", [id]);

    broadcastEntityEvent({
      entity: "news",
      action: "deleted",
      id,
      platform: "app",
      data: { id }
    });

    return { success: true };
  }

  async publishNews(id) {
    const existing = await pool.query("SELECT * FROM news_posts WHERE id = $1", [id]);
    if (existing.rows.length === 0) {
      throw new ApiError(404, "News post not found");
    }

    await pool.query(
      `UPDATE news_posts
       SET status = 'published', published_at = NOW(), updated_at = NOW()
       WHERE id = $1`,
      [id]
    );

    await this._notifyStudents(existing.rows[0].title, existing.rows[0].body || "New update available in the app.");

    broadcastEntityEvent({
      entity: "news",
      action: "published",
      id,
      platform: "app",
      data: { id, status: "published" }
    });

    return { success: true };
  }

  async unpublishNews(id) {
    const existing = await pool.query("SELECT * FROM news_posts WHERE id = $1", [id]);
    if (existing.rows.length === 0) {
      throw new ApiError(404, "News post not found");
    }

    await pool.query(
      `UPDATE news_posts
       SET status = 'draft', published_at = NULL, updated_at = NOW()
       WHERE id = $1`,
      [id]
    );

    broadcastEntityEvent({
      entity: "news",
      action: "unpublished",
      id,
      platform: "app",
      data: { id, status: "draft" }
    });

    return { success: true };
  }

  async _notifyStudents(title, message) {
    try {
      const students = await pool.query("SELECT id FROM users WHERE role = 'student' OR role IS NULL");
      for (const row of students.rows) {
        await pool.query(
          `INSERT INTO notifications (id, user_id, title, message, type, is_read, created_at)
           VALUES ($1, $2, $3, $4, 'news', false, NOW())`,
          [crypto.randomUUID(), row.id, title || "New Update", (message || "").slice(0, 500)]
        );
      }
    } catch (err) {
      console.warn("Failed to create student notifications for news:", err.message);
    }
  }

  _mapRow(row) {
    return {
      id: row.id,
      title: row.title,
      body: row.body,
      imageUrl: row.image_url,
      status: row.status,
      platform: row.platform,
      createdBy: row.created_by,
      createdAt: row.created_at,
      updatedAt: row.updated_at,
      publishedAt: row.published_at,
    };
  }
}

module.exports = new NewsService();

