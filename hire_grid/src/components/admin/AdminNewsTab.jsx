import React, { useState, useEffect } from "react";
import {
  Newspaper,
  Plus,
  Edit2,
  Trash2,
  Eye,
  EyeOff,
  Image as ImageIcon,
  CheckCircle,
  XCircle,
  Smartphone,
  Upload,
  RefreshCw,
  Search,
  AlertCircle
} from "lucide-react";
import { api } from "../../lib/api";
import { subscribeRealtime } from "../../lib/realtime";

export default function AdminNewsTab({ isContentManager = false, userName = "Admin" }) {
  const [newsList, setNewsList] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState("");
  const [filterStatus, setFilterStatus] = useState("all");

  // Form & Editing Modal State
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [imageUrl, setImageUrl] = useState("");
  const [status, setStatus] = useState("draft");
  const [uploadingImage, setUploadingImage] = useState(false);
  const [saving, setSaving] = useState(false);
  const [errorMsg, setErrorMsg] = useState("");
  const [toast, setToast] = useState(null);

  // Deletion Confirmation
  const [deleteId, setDeleteId] = useState(null);

  const showToast = (message, type = "success") => {
    setToast({ message, type });
    setTimeout(() => setToast(null), 3500);
  };

  const fetchNews = async () => {
    setLoading(true);
    try {
      const res = await api.get("/news");
      if (res.success && res.news) {
        setNewsList(res.news);
      }
    } catch (err) {
      console.error("Failed to load news:", err);
      showToast(err.message || "Failed to load news posts", "error");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchNews();

    const unsubRealtime = subscribeRealtime((event) => {
      if (event.entity === "news") {
        fetchNews();
      }
    });

    return () => unsubRealtime();
  }, []);

  const openCreateModal = () => {
    setEditingId(null);
    setTitle("");
    setBody("");
    setImageUrl("");
    setStatus("draft");
    setErrorMsg("");
    setIsModalOpen(true);
  };

  const openEditModal = (item) => {
    setEditingId(item.id);
    setTitle(item.title);
    setBody(item.body);
    setImageUrl(item.imageUrl || "");
    setStatus(item.status || "draft");
    setErrorMsg("");
    setIsModalOpen(true);
  };

  const handleImageFileChange = async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;

    const validTypes = ["image/jpeg", "image/png", "image/webp"];
    if (!validTypes.includes(file.type)) {
      setErrorMsg("Please upload a JPG, PNG, or WEBP image.");
      return;
    }

    if (file.size > 5 * 1024 * 1024) {
      setErrorMsg("Image size must be less than 5MB.");
      return;
    }

    setUploadingImage(true);
    setErrorMsg("");

    try {
      const fileName = `news-${Date.now()}-${file.name.replace(/[^a-zA-Z0-9.-]/g, "_")}`;
      const authRes = await api.get(
        `/storage/presigned-url?fileName=${encodeURIComponent(fileName)}&fileType=${encodeURIComponent(file.type)}&fileSize=${file.size}`
      );

      if (!authRes.success) {
        throw new Error(authRes.error || "Failed to authorize upload.");
      }

      const { provider, uploadUrl, publicUrl } = authRes;

      if (provider === "s3") {
        const response = await fetch(uploadUrl, {
          method: "PUT",
          headers: { "Content-Type": file.type },
          body: file
        });
        if (!response.ok) throw new Error("S3 upload failed");
        setImageUrl(publicUrl);
      } else {
        const formData = new FormData();
        formData.append("file", file, fileName);
        const response = await fetch(uploadUrl, { method: "POST", body: formData });
        const localRes = await response.json();
        if (!localRes.success) throw new Error(localRes.error || "Local upload failed");
        setImageUrl(localRes.publicUrl || publicUrl);
      }
      showToast("Image uploaded successfully!");
    } catch (err) {
      console.error("Image upload error:", err);
      setErrorMsg(err.message || "Failed to upload image");
    } finally {
      setUploadingImage(false);
    }
  };

  const handleSave = async (targetStatus) => {
    setSaving(true);
    setErrorMsg("");

    try {
      const payload = {
        title: title.trim() || "Announcement",
        body: body.trim(),
        imageUrl: imageUrl.trim() || null,
        status: targetStatus,
        platform: "app"
      };

      if (editingId) {
        await api.put(`/news/${editingId}`, payload);
        showToast(targetStatus === "published" ? "News updated & published live!" : "Draft updated successfully.");
      } else {
        await api.post("/news", payload);
        showToast(targetStatus === "published" ? "News published live to mobile app!" : "News saved as draft.");
      }

      setIsModalOpen(false);
      fetchNews();
    } catch (err) {
      console.error("Save news error:", err);
      setErrorMsg(err.message || "Failed to save news post");
    } finally {
      setSaving(false);
    }
  };

  const togglePublishStatus = async (item) => {
    try {
      if (item.status === "published") {
        await api.patch(`/news/${item.id}/unpublish`);
        showToast("News moved back to draft (hidden from app).");
      } else {
        await api.patch(`/news/${item.id}/publish`);
        showToast("News published live to mobile app!");
      }
      fetchNews();
    } catch (err) {
      showToast(err.message || "Failed to update status", "error");
    }
  };

  const handleDeleteConfirm = async () => {
    if (!deleteId) return;
    try {
      await api.delete(`/news/${deleteId}`);
      showToast("News post deleted successfully.");
      setDeleteId(null);
      fetchNews();
    } catch (err) {
      showToast(err.message || "Failed to delete news", "error");
    }
  };

  const filteredList = newsList.filter((item) => {
    const matchesSearch =
      item.title.toLowerCase().includes(searchQuery.toLowerCase()) ||
      item.body.toLowerCase().includes(searchQuery.toLowerCase());
    const matchesStatus = filterStatus === "all" || item.status === filterStatus;
    return matchesSearch && matchesStatus;
  });

  return (
    <div className="space-y-6">
      {/* Toast Notification */}
      {toast && (
        <div
          className={`fixed bottom-5 right-5 z-50 flex items-center gap-2 px-4 py-3 rounded-xl shadow-lg border text-xs font-semibold animate-in slide-in-from-bottom-2 duration-200 ${
            toast.type === "error"
              ? "bg-[#FEF2F2] dark:bg-[#7F1D1D] text-[#991B1B] dark:text-[#FCA5A5] border-[#FCA5A5] dark:border-[#991B1B]"
              : "bg-[#F0FDF4] dark:bg-[#14532D] text-[#166534] dark:text-[#86EFAC] border-[#BBF7D0] dark:border-[#166534]"
          }`}
        >
          {toast.type === "error" ? <XCircle className="w-4 h-4 shrink-0" /> : <CheckCircle className="w-4 h-4 shrink-0" />}
          <span>{toast.message}</span>
        </div>
      )}

      {/* Header Bar */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-white dark:bg-[#1F2937] p-5 rounded-2xl border border-[#E7E1D5] dark:border-[#374151] shadow-xs">
        <div>
          <div className="flex items-center gap-2.5">
            <div className="p-2 bg-[#FAF7F0] dark:bg-[#111827] rounded-xl text-[#14532D] dark:text-[#22C55E]">
              <Newspaper className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-lg font-bold text-[#374151] dark:text-[#F3F4F6]">News & Announcements</h2>
              <div className="flex items-center gap-1.5 mt-0.5">
                <Smartphone className="w-3.5 h-3.5 text-[#14532D] dark:text-[#22C55E]" />
                <span className="text-xs font-medium text-[#14532D] dark:text-[#22C55E]">
                  This news is visible in the mobile app only.
                </span>
              </div>
            </div>
          </div>
        </div>

        <button
          onClick={openCreateModal}
          className="flex items-center justify-center gap-2 px-4 py-2.5 bg-[#14532D] hover:bg-[#0F4224] dark:bg-[#22C55E] dark:hover:bg-[#16A34A] text-white dark:text-[#111827] text-xs font-bold rounded-xl shadow-xs transition-colors cursor-pointer shrink-0"
        >
          <Plus className="w-4 h-4" />
          <span>Create News Post</span>
        </button>
      </div>

      {/* Filter and Search Bar */}
      <div className="flex flex-col sm:flex-row gap-3 items-center justify-between">
        <div className="relative w-full sm:w-72">
          <Search className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 text-[#9CA3AF]" />
          <input
            type="text"
            placeholder="Search news..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="w-full pl-9 pr-3 py-2 text-xs bg-white dark:bg-[#1F2937] border border-[#E7E1D5] dark:border-[#374151] rounded-xl text-[#374151] dark:text-[#F3F4F6] focus:outline-hidden focus:ring-1 focus:ring-[#14532D] dark:focus:ring-[#22C55E]"
          />
        </div>

        <div className="flex items-center gap-2 w-full sm:w-auto">
          <button
            onClick={() => setFilterStatus("all")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${
              filterStatus === "all"
                ? "bg-[#14532D] text-white dark:bg-[#22C55E] dark:text-[#111827]"
                : "bg-white dark:bg-[#1F2937] text-[#6B7280] dark:text-[#9CA3AF] border border-[#E7E1D5] dark:border-[#374151]"
            }`}
          >
            All ({newsList.length})
          </button>
          <button
            onClick={() => setFilterStatus("published")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${
              filterStatus === "published"
                ? "bg-[#14532D] text-white dark:bg-[#22C55E] dark:text-[#111827]"
                : "bg-white dark:bg-[#1F2937] text-[#6B7280] dark:text-[#9CA3AF] border border-[#E7E1D5] dark:border-[#374151]"
            }`}
          >
            Published ({newsList.filter((n) => n.status === "published").length})
          </button>
          <button
            onClick={() => setFilterStatus("draft")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${
              filterStatus === "draft"
                ? "bg-[#14532D] text-white dark:bg-[#22C55E] dark:text-[#111827]"
                : "bg-white dark:bg-[#1F2937] text-[#6B7280] dark:text-[#9CA3AF] border border-[#E7E1D5] dark:border-[#374151]"
            }`}
          >
            Drafts ({newsList.filter((n) => n.status === "draft").length})
          </button>
          <button
            onClick={fetchNews}
            className="p-2 rounded-lg bg-white dark:bg-[#1F2937] border border-[#E7E1D5] dark:border-[#374151] text-[#6B7280] dark:text-[#9CA3AF] hover:text-[#14532D] dark:hover:text-[#22C55E] transition-colors cursor-pointer"
            title="Refresh"
          >
            <RefreshCw className={`w-4 h-4 ${loading ? "animate-spin" : ""}`} />
          </button>
        </div>
      </div>

      {/* News Table / List */}
      <div className="bg-white dark:bg-[#1F2937] border border-[#E7E1D5] dark:border-[#374151] rounded-2xl shadow-xs overflow-hidden">
        {loading ? (
          <div className="py-16 text-center">
            <div className="w-8 h-8 border-2 border-[#14532D] dark:border-[#22C55E] border-t-transparent rounded-full animate-spin mx-auto mb-3"></div>
            <p className="text-xs text-[#6B7280] dark:text-[#9CA3AF]">Loading news posts...</p>
          </div>
        ) : filteredList.length === 0 ? (
          <div className="py-16 text-center space-y-2">
            <Newspaper className="w-10 h-10 text-[#9CA3AF] mx-auto opacity-50" />
            <p className="text-sm font-semibold text-[#374151] dark:text-[#F3F4F6]">No news posts found</p>
            <p className="text-xs text-[#6B7280] dark:text-[#9CA3AF] max-w-sm mx-auto">
              Create an announcement or news post to notify mobile app students about company drives, updates, or tips.
            </p>
            <button
              onClick={openCreateModal}
              className="mt-3 px-4 py-2 bg-[#14532D] text-white rounded-xl text-xs font-bold hover:bg-[#0F4224] transition-colors cursor-pointer inline-flex items-center gap-1.5"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>Create First Post</span>
            </button>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-[#FAF7F0] dark:bg-[#111827] border-b border-[#E7E1D5] dark:border-[#374151] text-[#6B7280] dark:text-[#9CA3AF] font-bold uppercase tracking-wider text-[11px]">
                  <th className="py-3 px-4">Post</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4">Platform</th>
                  <th className="py-3 px-4">Published Date</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E7E1D5] dark:divide-[#374151]">
                {filteredList.map((item) => (
                  <tr
                    key={item.id}
                    className="hover:bg-[#FAF7F0]/50 dark:hover:bg-[#111827]/50 transition-colors"
                  >
                    <td className="py-3.5 px-4 max-w-md">
                      <div className="flex items-start gap-3">
                        {item.imageUrl ? (
                          <img
                            src={item.imageUrl}
                            alt=""
                            className="w-12 h-12 rounded-lg object-cover border border-[#E7E1D5] dark:border-[#374151] shrink-0"
                          />
                        ) : (
                          <div className="w-12 h-12 rounded-lg bg-[#FAF7F0] dark:bg-[#111827] border border-[#E7E1D5] dark:border-[#374151] flex items-center justify-center shrink-0 text-[#9CA3AF]">
                            <ImageIcon className="w-5 h-5 opacity-40" />
                          </div>
                        )}
                        <div className="min-w-0 flex-1">
                          <p className="font-bold text-[#374151] dark:text-[#F3F4F6] truncate">{item.title}</p>
                          <p className="text-[#6B7280] dark:text-[#9CA3AF] text-[11px] line-clamp-2 mt-0.5">
                            {item.body}
                          </p>
                        </div>
                      </div>
                    </td>
                    <td className="py-3.5 px-4">
                      {item.status === "published" ? (
                        <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-[#DCFCE7] text-[#166534] dark:bg-[#14532D] dark:text-[#86EFAC]">
                          <span className="w-1.5 h-1.5 rounded-full bg-[#16A34A] animate-pulse"></span>
                          Published
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-[#F3F4F6] text-[#4B5563] dark:bg-[#374151] dark:text-[#D1D5DB]">
                          Draft
                        </span>
                      )}
                    </td>
                    <td className="py-3.5 px-4">
                      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-semibold bg-[#E0E7FF] text-[#3730A3] dark:bg-[#312E81] dark:text-[#C7D2FE]">
                        <Smartphone className="w-3 h-3" />
                        App Only
                      </span>
                    </td>
                    <td className="py-3.5 px-4 text-[#6B7280] dark:text-[#9CA3AF] text-[11px]">
                      {item.publishedAt ? new Date(item.publishedAt).toLocaleDateString() : "—"}
                    </td>
                    <td className="py-3.5 px-4 text-right">
                      <div className="flex items-center justify-end gap-1">
                        <button
                          onClick={() => togglePublishStatus(item)}
                          title={item.status === "published" ? "Unpublish (revert to draft)" : "Publish live"}
                          className={`p-1.5 rounded-lg transition-colors cursor-pointer ${
                            item.status === "published"
                              ? "hover:bg-[#FEF3C7] text-[#B45309] dark:hover:bg-[#78350F] dark:text-[#FBBF24]"
                              : "hover:bg-[#DCFCE7] text-[#166534] dark:hover:bg-[#14532D] dark:text-[#86EFAC]"
                          }`}
                        >
                          {item.status === "published" ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                        </button>
                        <button
                          onClick={() => openEditModal(item)}
                          title="Edit news"
                          className="p-1.5 rounded-lg hover:bg-[#FAF7F0] dark:hover:bg-[#111827] text-[#6B7280] dark:text-[#9CA3AF] hover:text-[#14532D] dark:hover:text-[#22C55E] transition-colors cursor-pointer"
                        >
                          <Edit2 className="w-4 h-4" />
                        </button>
                        <button
                          onClick={() => setDeleteId(item.id)}
                          title="Delete news"
                          className="p-1.5 rounded-lg hover:bg-[#FEE2E2] dark:hover:bg-[#7F1D1D] text-[#9CA3AF] hover:text-[#DC2626] dark:hover:text-[#F87171] transition-colors cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Create / Edit Modal with Mobile Live Preview */}
      {isModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 backdrop-blur-xs flex items-center justify-center p-4 overflow-y-auto">
          <div className="bg-white dark:bg-[#1F2937] rounded-3xl border border-[#E7E1D5] dark:border-[#374151] max-w-4xl w-full shadow-2xl overflow-hidden animate-in fade-in zoom-in-95 duration-150">
            {/* Modal Header */}
            <div className="px-6 py-4 border-b border-[#E7E1D5] dark:border-[#374151] flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Newspaper className="w-5 h-5 text-[#14532D] dark:text-[#22C55E]" />
                <h3 className="text-base font-bold text-[#374151] dark:text-[#F3F4F6]">
                  {editingId ? "Edit News Post" : "Create New Announcement / News"}
                </h3>
              </div>
              <button
                onClick={() => setIsModalOpen(false)}
                className="text-[#9CA3AF] hover:text-[#374151] dark:hover:text-[#F3F4F6] text-xl font-bold cursor-pointer"
              >
                &times;
              </button>
            </div>

            {/* Modal Content: 2-Column (Form on Left, Live Mobile Preview on Right) */}
            <div className="p-6 grid grid-cols-1 md:grid-cols-2 gap-6 max-h-[75vh] overflow-y-auto custom-scrollbar">
              {/* Left Column: Form */}
              <div className="space-y-4">
                {errorMsg && (
                  <div className="p-3 bg-[#FEE2E2] dark:bg-[#7F1D1D] text-[#991B1B] dark:text-[#FCA5A5] rounded-xl text-xs flex items-center gap-2 font-medium">
                    <AlertCircle className="w-4 h-4 shrink-0" />
                    <span>{errorMsg}</span>
                  </div>
                )}

                <div>
                  <label className="block text-xs font-bold text-[#374151] dark:text-[#F3F4F6] mb-1">
                    Title (Optional)
                  </label>
                  <input
                    type="text"
                    value={title}
                    onChange={(e) => setTitle(e.target.value)}
                    placeholder="e.g. Google Placement Drive Registrations Open"
                    className="w-full px-3 py-2 text-xs bg-white dark:bg-[#111827] border border-[#E7E1D5] dark:border-[#374151] rounded-xl text-[#374151] dark:text-[#F3F4F6] focus:outline-hidden focus:ring-1 focus:ring-[#14532D]"
                  />
                </div>

                <div>
                  <label className="block text-xs font-bold text-[#374151] dark:text-[#F3F4F6] mb-1">
                    Description / Information (Optional)
                  </label>
                  <textarea
                    rows={6}
                    value={body}
                    onChange={(e) => setBody(e.target.value)}
                    placeholder="Provide full details, eligibility, test dates, and steps for students..."
                    className="w-full px-3 py-2 text-xs bg-white dark:bg-[#111827] border border-[#E7E1D5] dark:border-[#374151] rounded-xl text-[#374151] dark:text-[#F3F4F6] focus:outline-hidden focus:ring-1 focus:ring-[#14532D] resize-none"
                  />
                </div>

                <div>
                  <label className="block text-xs font-bold text-[#374151] dark:text-[#F3F4F6] mb-1">
                    Cover Image (Optional)
                  </label>
                  <div className="space-y-2">
                    <div className="flex items-center gap-2">
                      <label className="flex items-center gap-1.5 px-3 py-2 rounded-xl border border-[#E7E1D5] dark:border-[#374151] bg-[#FAF7F0] dark:bg-[#111827] hover:bg-[#EFECE6] text-xs font-semibold text-[#374151] dark:text-[#F3F4F6] transition-colors cursor-pointer">
                        <Upload className="w-3.5 h-3.5 text-[#14532D] dark:text-[#22C55E]" />
                        <span>{uploadingImage ? "Uploading..." : "Upload File"}</span>
                        <input
                          type="file"
                          accept="image/png,image/jpeg,image/webp"
                          onChange={handleImageFileChange}
                          disabled={uploadingImage}
                          className="hidden"
                        />
                      </label>
                      <span className="text-[10px] text-[#9CA3AF]">or paste image URL below</span>
                    </div>

                    <input
                      type="url"
                      value={imageUrl}
                      onChange={(e) => setImageUrl(e.target.value)}
                      placeholder="https://... or uploaded image URL"
                      className="w-full px-3 py-2 text-xs bg-white dark:bg-[#111827] border border-[#E7E1D5] dark:border-[#374151] rounded-xl text-[#374151] dark:text-[#F3F4F6] focus:outline-hidden"
                    />
                  </div>
                </div>

                <div className="p-3 bg-[#FAF7F0] dark:bg-[#111827] rounded-xl border border-[#E7E1D5] dark:border-[#374151]">
                  <p className="text-[11px] font-semibold text-[#14532D] dark:text-[#22C55E] flex items-center gap-1.5">
                    <Smartphone className="w-3.5 h-3.5 shrink-0" />
                    Target Platform: Mobile App Only
                  </p>
                  <p className="text-[10px] text-[#6B7280] dark:text-[#9CA3AF] mt-0.5">
                    This post will appear directly on students' mobile app dashboard. It is automatically hidden from web.
                  </p>
                </div>
              </div>

              {/* Right Column: Live Mobile Preview Card */}
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-bold text-[#6B7280] dark:text-[#9CA3AF] uppercase tracking-wider">
                    Mobile App Preview
                  </span>
                  <span className="text-[10px] bg-[#FAF7F0] dark:bg-[#111827] px-2 py-0.5 rounded-md font-medium text-[#6B7280]">
                    Interactive
                  </span>
                </div>

                {/* Simulated Mobile Card Frame */}
                <div className="bg-[#FAF7F0] dark:bg-[#111827] p-4 rounded-2xl border border-[#E7E1D5] dark:border-[#374151]">
                  <div className="bg-white dark:bg-[#1F2937] rounded-xl border border-[#E7E1D5] dark:border-[#374151] overflow-hidden shadow-xs">
                    {imageUrl ? (
                      <div className="h-36 w-full overflow-hidden bg-slate-100">
                        <img
                          src={imageUrl}
                          alt="Preview"
                          className="w-full h-full object-cover"
                          onError={(e) => {
                            e.target.src = "https://images.unsplash.com/photo-1585829365295-ab7cd400c167?w=400";
                          }}
                        />
                      </div>
                    ) : (
                      <div className="h-28 w-full bg-[#FAF7F0] dark:bg-[#111827] flex flex-col items-center justify-center text-[#9CA3AF] border-b border-[#E7E1D5] dark:border-[#374151]">
                        <ImageIcon className="w-6 h-6 opacity-30 mb-1" />
                        <span className="text-[10px]">No image (card displays text only)</span>
                      </div>
                    )}

                    <div className="p-3.5 space-y-1.5">
                      <div className="flex items-center justify-between text-[10px] text-[#6B7280] dark:text-[#9CA3AF]">
                        <span className="font-semibold text-[#14532D] dark:text-[#22C55E]">Latest Update</span>
                        <span>Just now</span>
                      </div>
                      <h4 className="text-xs font-bold text-[#374151] dark:text-[#F3F4F6] line-clamp-2">
                        {title || "News Title Preview"}
                      </h4>
                      <p className="text-[11px] text-[#6B7280] dark:text-[#9CA3AF] line-clamp-3">
                        {body || "News body preview will appear here..."}
                      </p>
                      <div className="pt-2 flex justify-end">
                        <span className="text-[10px] font-bold text-[#14532D] dark:text-[#22C55E]">Read More &rarr;</span>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>

            {/* Modal Footer */}
            <div className="px-6 py-4 bg-[#FAF7F0] dark:bg-[#111827] border-t border-[#E7E1D5] dark:border-[#374151] flex items-center justify-between">
              <button
                onClick={() => setIsModalOpen(false)}
                className="px-4 py-2 text-xs font-semibold text-[#6B7280] dark:text-[#9CA3AF] hover:text-[#374151] cursor-pointer"
              >
                Cancel
              </button>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  disabled={saving || uploadingImage}
                  onClick={() => handleSave("draft")}
                  className="px-4 py-2 bg-white dark:bg-[#1F2937] border border-[#E7E1D5] dark:border-[#374151] text-[#374151] dark:text-[#F3F4F6] hover:bg-[#FAF7F0] rounded-xl text-xs font-bold transition-colors cursor-pointer disabled:opacity-50"
                >
                  Save as Draft
                </button>
                <button
                  type="button"
                  disabled={saving || uploadingImage}
                  onClick={() => handleSave("published")}
                  className="px-5 py-2 bg-[#14532D] hover:bg-[#0F4224] dark:bg-[#22C55E] dark:hover:bg-[#16A34A] text-white dark:text-[#111827] rounded-xl text-xs font-bold transition-colors cursor-pointer shadow-xs disabled:opacity-50"
                >
                  {saving ? "Saving..." : "Publish to App"}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Delete Confirmation Modal */}
      {deleteId && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white dark:bg-[#1F2937] rounded-2xl border border-[#E7E1D5] dark:border-[#374151] max-w-sm w-full p-6 text-center space-y-4 shadow-xl">
            <div className="w-10 h-10 rounded-full bg-[#FEE2E2] dark:bg-[#7F1D1D] text-[#DC2626] dark:text-[#FCA5A5] flex items-center justify-center mx-auto">
              <Trash2 className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-sm font-bold text-[#374151] dark:text-[#F3F4F6]">Delete News Post?</h4>
              <p className="text-xs text-[#6B7280] dark:text-[#9CA3AF] mt-1">
                This post will be permanently deleted and immediately removed from the mobile app.
              </p>
            </div>
            <div className="flex gap-2 justify-center pt-2">
              <button
                onClick={() => setDeleteId(null)}
                className="px-4 py-2 text-xs font-semibold text-[#6B7280] dark:text-[#9CA3AF] hover:bg-[#FAF7F0] dark:hover:bg-[#111827] rounded-xl"
              >
                Cancel
              </button>
              <button
                onClick={handleDeleteConfirm}
                className="px-4 py-2 text-xs font-bold text-white bg-[#DC2626] hover:bg-[#B91C1C] rounded-xl shadow-xs"
              >
                Delete Post
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
