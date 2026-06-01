// Assets/Editor/SmartFolderIcons.cs

using UnityEditor;
using UnityEngine;
using System.IO;

[InitializeOnLoad]
public static class SmartFolderIcons
{
    private const string IconReferenceFileName = ".FolderIconAsset.txt";

    static SmartFolderIcons()
    {
        EditorApplication.projectWindowItemOnGUI += DrawFolderIcon;
    }

    private static void DrawFolderIcon(string guid, Rect selectionRect)
    {
        string folderPath = AssetDatabase.GUIDToAssetPath(guid);

        if (!AssetDatabase.IsValidFolder(folderPath))
            return;

        Rect iconRect = GetIconRect(selectionRect);
        Rect nameRect = GetNameRect(selectionRect, iconRect);

        HandleDragAndDrop(folderPath, nameRect);

        Texture2D icon = GetFolderIcon(folderPath);

        if (icon == null)
            return;

        GUI.DrawTexture(iconRect, icon, ScaleMode.ScaleToFit, true);
    }

    private static void HandleDragAndDrop(string folderPath, Rect nameRect)
    {
        Event evt = Event.current;

        if (!nameRect.Contains(evt.mousePosition))
            return;

        if (evt.type != EventType.DragUpdated && evt.type != EventType.DragPerform)
            return;

        // Important: only allow ONE dragged item to become the icon.
        // Multiple dragged items are ignored so Unity can handle them normally.
        if (DragAndDrop.objectReferences.Length != 1)
            return;

        Object draggedObject = DragAndDrop.objectReferences[0];
        string draggedPath = AssetDatabase.GetAssetPath(draggedObject);

        if (string.IsNullOrEmpty(draggedPath))
            return;

        DragAndDrop.visualMode = DragAndDropVisualMode.Copy;

        if (evt.type == EventType.DragPerform)
        {
            DragAndDrop.AcceptDrag();
            SaveIconReference(folderPath, draggedPath);
            EditorApplication.RepaintProjectWindow();
        }

        evt.Use();
    }

    private static Texture2D GetFolderIcon(string folderPath)
    {
        string referencedAssetPath = LoadIconReference(folderPath);

        if (!string.IsNullOrEmpty(referencedAssetPath))
        {
            Object asset = AssetDatabase.LoadMainAssetAtPath(referencedAssetPath);

            if (asset != null)
            {
                Texture2D preview = AssetPreview.GetAssetPreview(asset);

                if (preview == null)
                    preview = AssetPreview.GetMiniThumbnail(asset);

                if (preview != null)
                    return preview;
            }
        }

        return FindImageIconInsideFolder(folderPath);
    }

    private static void SaveIconReference(string folderPath, string assetPath)
    {
        string guid = AssetDatabase.AssetPathToGUID(assetPath);
        string referencePath = GetReferencePath(folderPath);

        File.WriteAllText(referencePath, guid);
        AssetDatabase.ImportAsset(referencePath);
    }

    private static string LoadIconReference(string folderPath)
    {
        string referencePath = GetReferencePath(folderPath);

        if (!File.Exists(referencePath))
            return null;

        string guid = File.ReadAllText(referencePath).Trim();

        if (string.IsNullOrEmpty(guid))
            return null;

        return AssetDatabase.GUIDToAssetPath(guid);
    }

    private static Texture2D FindImageIconInsideFolder(string folderPath)
    {
        string[] names =
        {
            "FolderIcon.png",
            "Icon.png",
            "Preview.png",
            "_Icon.png"
        };

        foreach (string name in names)
        {
            string path = Path.Combine(folderPath, name).Replace("\\", "/");
            Texture2D icon = AssetDatabase.LoadAssetAtPath<Texture2D>(path);

            if (icon != null)
                return icon;
        }

        return null;
    }

    private static string GetReferencePath(string folderPath)
    {
        return Path.Combine(folderPath, IconReferenceFileName).Replace("\\", "/");
    }

    private static Rect GetIconRect(Rect selectionRect)
    {
        if (selectionRect.height <= 20)
            return new Rect(selectionRect.x, selectionRect.y, 16, 16);

        float size = selectionRect.width * 0.75f;

        return new Rect(
            selectionRect.x + (selectionRect.width - size) / 2f,
            selectionRect.y + 4f,
            size,
            size
        );
    }

    private static Rect GetNameRect(Rect selectionRect, Rect iconRect)
    {
        if (selectionRect.height <= 20)
        {
            return new Rect(
                iconRect.xMax + 2f,
                selectionRect.y,
                selectionRect.width - iconRect.width - 2f,
                selectionRect.height
            );
        }

        return new Rect(
            selectionRect.x,
            iconRect.yMax,
            selectionRect.width,
            selectionRect.yMax - iconRect.yMax
        );
    }

    [MenuItem("Assets/Smart Folder Icon/Reset Folder Icon", true)]
    private static bool ValidateResetFolderIcon()
    {
        foreach (Object obj in Selection.objects)
        {
            string path = AssetDatabase.GetAssetPath(obj);

            if (AssetDatabase.IsValidFolder(path))
                return true;
        }

        return false;
    }

    [MenuItem("Assets/Smart Folder Icon/Reset Folder Icon")]
    private static void ResetFolderIcon()
    {
        foreach (Object obj in Selection.objects)
        {
            string folderPath = AssetDatabase.GetAssetPath(obj);

            if (!AssetDatabase.IsValidFolder(folderPath))
                continue;

            string referencePath = GetReferencePath(folderPath);

            if (File.Exists(referencePath))
            {
                File.Delete(referencePath);

                string metaPath = referencePath + ".meta";
                if (File.Exists(metaPath))
                    File.Delete(metaPath);
            }
        }

        AssetDatabase.Refresh();
        EditorApplication.RepaintProjectWindow();
    }
}