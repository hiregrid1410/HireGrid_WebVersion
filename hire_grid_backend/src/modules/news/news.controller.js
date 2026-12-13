const newsService = require("./news.service");

class NewsController {
  async getAllNewsAdmin(req, res, next) {
    try {
      const news = await newsService.getAllNewsAdmin(req.query);
      res.json({ success: true, news });
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async getPublishedNews(req, res, next) {
    try {
      const news = await newsService.getPublishedNews(req);
      res.json({ success: true, news });
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async getNewsById(req, res, next) {
    try {
      const item = await newsService.getNewsById(req.params.id);
      res.json({ success: true, news: item });
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async createNews(req, res, next) {
    try {
      const result = await newsService.createNews(req.body, req.user);
      res.json(result);
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async updateNews(req, res, next) {
    try {
      const result = await newsService.updateNews(req.params.id, req.body, req.user);
      res.json(result);
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async deleteNews(req, res, next) {
    try {
      const result = await newsService.deleteNews(req.params.id);
      res.json(result);
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async publishNews(req, res, next) {
    try {
      const result = await newsService.publishNews(req.params.id);
      res.json(result);
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }

  async unpublishNews(req, res, next) {
    try {
      const result = await newsService.unpublishNews(req.params.id);
      res.json(result);
    } catch (err) {
      res.status(err.statusCode || 500).json({ error: err.message });
    }
  }
}

module.exports = new NewsController();

