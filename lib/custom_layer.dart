/// Drawing with Flutter GPU inside the map: extend [VmapCustomLayer] and hand
/// it to the map.
///
/// The Flutter GPU names exported here are `package:flutter_gpu`'s own on
/// phones and desktops, and the same API over WebGL2 on the web, so one layer
/// draws on both. Load shaders with [loadShaderLibraryAsync], from a bundle
/// built by the app's own hook with `package:flutter_gpu_shaders`.
library;

export 'src/gpu/gpu_shim/gpu.dart'
    show
        BlendFactor,
        BlendOperation,
        BufferView,
        ColorAttachment,
        ColorBlendEquation,
        CommandBuffer,
        CompareFunction,
        CullMode,
        DepthStencilAttachment,
        DeviceBuffer,
        GpuContext,
        IndexType,
        LoadAction,
        MinMagFilter,
        MipFilter,
        PixelFormat,
        PolygonMode,
        PrimitiveType,
        RenderPass,
        RenderPipeline,
        RenderTarget,
        SamplerAddressMode,
        SamplerOptions,
        Scissor,
        Shader,
        ShaderLibrary,
        StencilConfig,
        StorageMode,
        StoreAction,
        Texture,
        UniformSlot,
        VertexAttribute,
        VertexBuffer,
        VertexFormat,
        VertexLayout,
        VertexStepMode,
        Viewport,
        WindingOrder,
        gpuContext,
        loadShaderLibraryAsync;
export 'src/render/custom_layer.dart' show VmapCustomFrame, VmapCustomLayer;
