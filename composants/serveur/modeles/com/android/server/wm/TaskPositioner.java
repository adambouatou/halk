package com.android.server.wm; import android.graphics.*; import android.view.*; import android.util.*;
class TaskPositioner { int mCtrlType, mMinVisibleWidth, mMinVisibleHeight; float mStartDragX, mStartDragY; DisplayContent mDisplayContent; Task mTask; Rect mWindowOriginalBounds, mWindowDragBounds; }
